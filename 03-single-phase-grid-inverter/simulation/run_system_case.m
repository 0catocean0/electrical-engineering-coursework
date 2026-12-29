function r = run_system_case(s,q,step)
% 运行单个开关模型工况并分析能量、功率和谐波。
if nargin<3,step=q.Ts_power_s;end
mdl='grid_inverter_system';input=Simulink.SimulationInput(mdl);
input=input.setModelParameter('FixedStep',num2str(step,17));
input=input.setBlockParameter([mdl '/powergui'],'SampleTime',num2str(step,17));
b=q.boost;a=q.inverter;
b.controller_cfg(5)=s.profile_cfg(4);
b.sensor_cfg=[round(b.Ts_control_s/step);s.profile_cfg(4);s.profile_cfg(4);0];
b.pwm_cfg(2)=step;a.pwm_cfg(2)=step;q.extrema_cfg(8)=step;
vars=struct('T_stop',s.stop_s,'capture_start_s',s.stop_s-0.2, ...
    'grid_cfg',s.grid_cfg,'profile_cfg',s.profile_cfg,'Ts_power',step, ...
    'Vin_initial',s.profile_cfg(4),'boost_cfg',b.controller_cfg, ...
    'boost_sensor_cfg',b.sensor_cfg,'boost_pwm_cfg',b.pwm_cfg, ...
    'inv_pwm_cfg',a.pwm_cfg,'extrema_cfg',q.extrema_cfg);
names=fieldnames(vars);
for k=1:numel(names),input=input.setVariable(names{k},vars.(names{k}),'Workspace',mdl);end
timer=tic;out=sim(input);elapsed=toc(timer);
[t,x]=unpack(out.system_log);[tf,xf]=unpack(out.system_fast_log);
assert(size(x,2)==65 && size(xf,2)==35,'SYS:Log','Unexpected log width.');
assert(all(isfinite(x(:))) && all(isfinite(xf(:))),'SYS:Finite','Nonfinite trajectory.');
current_balance=xf(:,1)-xf(:,2)-xf(:,3);
assert(max(abs(current_balance))<1e-5,'SYS:CurrentBalance', ...
    'Check the polarity and wiring of the three LCL current measurements.');
ticks=round(tf/q.Ts_log_s);start=round((s.stop_s-0.2)/q.Ts_log_s);stop=round(s.stop_s/q.Ts_log_s);
inside=ticks>=start & ticks<=stop;tf=tf(inside);xf=xf(inside,:);ticks=ticks(inside);
assert(numel(ticks)==200001 && ticks(1)==start && ticks(end)==stop && all(diff(ticks)==1), ...
    'SYS:Window','Incomplete steady window or missing endpoint for energy accounting.');
endpoints=xf([1 end],[19 25:35]);duration=0.2;
power=(xf(end,25:32)-xf(1,25:32))/duration;
energy_rate=(xf(end,19)-xf(1,19))/duration;
component_rates=(xf(end,33:35)-xf(1,33:35))/duration;
tf=tf(1:end-1);xf=xf(1:end-1,:); % 去除重复端点，保留整周期 FFT 窗。
f=s.grid_cfg(2);if s.stop_s-0.2>=s.grid_cfg(4),f=s.grid_cfg(3);end
m=inverter_power_metrics(tf,xf(:,5),xf(:,2),f);
target=s.profile_cfg(1);if s.stop_s-0.2>=s.profile_cfg(3),target=s.profile_cfg(2);end
truth=s.grid_cfg(5)+2*pi*(s.grid_cfg(2)*t+(s.grid_cfg(3)-s.grid_cfg(2))*max(t-s.grid_cfg(4),0))+s.grid_cfg(6)*double(t>=s.grid_cfg(7));
phase_error=atan2(sin(x(:,13)-truth),cos(x(:,13)-truth))*180/pi;
ftruth=s.grid_cfg(2)+(s.grid_cfg(3)-s.grid_cfg(2))*double(t>=s.grid_cfg(4));
ferror=x(:,14)-ftruth;tail=t>=s.stop_s-0.2 & t<s.stop_s;
m.Case=s.name;m.Runtime_s=elapsed;m.PowerTarget_W=target;
m.PowerError_percent=100*(power(2)-target)/target;
m.InputPower_W=power(1);m.GridPowerMeter_W=power(2);
m.ModelEfficiency_percent=100*power(2)/power(1);
m.StoredEnergyChange_W=energy_rate;
m.AccountedLoss_W=power(1)-power(2)-energy_rate;
m.BoostStageLoss_W=power(1)-power(3)-component_rates(1);
m.DCbusLoss_W=power(3)-power(4)-component_rates(2);
m.BridgeLoss_W=power(4)-power(5);
m.FilterLoss_W=power(5)-power(2)-component_rates(3);
m.ESRResistiveLoss_W=power(6);m.BoostCopperLoss_W=power(7);m.FilterResistiveLoss_W=power(8);
m.BusMean_V=mean(xf(:,6));m.BusRipple_Vpp=max(xf(:,6))-min(xf(:,6));
vf=fft(xf(:,6))/size(xf,1);cycles=round(f*duration);
m.BusDoubleFrequencyRipple_Vpp=4*abs(vf(2*cycles+1));
m.PeakBoostCurrent_A=max(x(:,43));m.PeakInverterCurrent_A=max(x(:,44));m.PeakGridCurrent_A=max(x(:,45));
m.PeakBus_V=max(x(:,46));m.Fault=max(x(:,48));m.ShootThrough=max(x(:,64));
m.FinalBusMin_V=min(xf(:,6));m.FinalBusMax_V=max(xf(:,6));
m.MaxPhaseError_deg=max(abs(phase_error(tail)));m.MaxFrequencyError_Hz=max(abs(ferror(tail)));
m.TrackingRMSE_A=sqrt(mean((x(tail,2)-x(tail,21)).^2));
m.ConnectTime_s=NaN;m.ConnectVoltageDifference_V=NaN;m.PrecloseMismatchRMS_V=NaN;
j=find(x(:,65)>0,1);
if ~isempty(j)
    m.ConnectTime_s=t(j);m.ConnectVoltageDifference_V=x(j,10)-x(j,5);
    before=t>=t(j)-0.04 & t<t(j);
    m.PrecloseMismatchRMS_V=sqrt(mean((x(before,10)-x(before,5)).^2));
end
tracking=sqrt(movmean((x(:,2)-x(:,21)).^2,[round(0.02/q.Ts_state_s)-1,0]));
good=abs(phase_error)<1 & abs(ferror)<0.1 & tracking<0.15 & ...
    abs(x(:,26)-target)<1 & abs(x(:,37)-400)<8 & x(:,65)>0 & x(:,48)==0;
recovery=NaN(size(s.events_s));
for k=1:numel(s.events_s)
    available=t>=s.events_s(k);
    if k<numel(s.events_s),available=available & t<s.events_s(k+1);end
    tr=t(available);g=good(available);dwell=round(0.04/q.Ts_state_s);
    jj=find(movsum(double(g),[dwell 0])>=dwell+1,1);
    if ~isempty(jj),recovery(k)=tr(jj)-s.events_s(k);end
end
m.WorstRecovery_s=NaN;if ~isempty(recovery),m.WorstRecovery_s=max(recovery);end
safe=m.Fault==0 && m.ShootThrough==0 && m.PeakBoostCurrent_A<b.fast_current_trip_A && ...
    m.PeakInverterCurrent_A<a.fast_i1_trip_A && m.PeakGridCurrent_A<a.fast_ig_trip_A && m.PeakBus_V<430;
recovery_ok=isempty(recovery) || all(isfinite(recovery) & recovery<=0.50);
m.Pass=safe && abs(m.PowerError_percent)<2 && m.TruePF>0.99 && m.THD40_percent<5 && ...
    m.BroadbandDistortion_percent<5 && abs(m.BusMean_V-400)<8 && m.BusRipple_Vpp<8 && ...
    m.FinalBusMin_V>380 && m.FinalBusMax_V<415 && m.ModelEfficiency_percent>90 && ...
    m.ModelEfficiency_percent<100 && abs(energy_rate)<2 && m.AccountedLoss_W>0 && ...
    m.MaxPhaseError_deg<1 && m.MaxFrequencyError_Hz<0.1 && ...
    isfinite(m.ConnectTime_s) && m.ConnectTime_s<0.95 && m.PrecloseMismatchRMS_V<15 && recovery_ok;
r=struct('name',s.name,'time',t,'data',x,'fast_time',tf,'fast_data',xf, ...
    'metrics',m,'energy_endpoints',endpoints,'power_meters_W',power, ...
    'phase_error_deg',phase_error,'frequency_error_Hz',ferror,'recovery_s',recovery, ...
    'scenario',s,'parameters',q,'power_step_s',step,'log_step_s',q.Ts_log_s);
fprintf('SYSTEM %s pass=%d P=%.3fW Pin=%.3fW etaModel=%.4f%% PF=%.7f THD=%.3f%% BB=%.3f%% Bus=%.3fV/%.3fVpp close=%.5fs recovery=%.5fs [%.1fs]\n', ...
    s.name,m.Pass,m.GridPowerMeter_W,m.InputPower_W,m.ModelEfficiency_percent,m.TruePF, ...
    m.THD40_percent,m.BroadbandDistortion_percent,m.BusMean_V,m.BusRipple_Vpp,m.ConnectTime_s,m.WorstRecovery_s,elapsed);
end
function [t,x]=unpack(v)
t=v.Time(:);x=squeeze(v.Data);if size(x,1)~=numel(t),x=x';end
end
