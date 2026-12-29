function r = run_inverter_case(model_type,s,a,power_step)
%RUN_INVERTER_CASE Run one real Simulink case and evaluate raw PCC waveforms.
if nargin<4,power_step=a.Ts_power_s;end
mdl=['inverter_' model_type '_test'];
input=Simulink.SimulationInput(mdl);
if strcmp(model_type,'switching')
    % SPS network discretization is initialized by the powergui mask. Set its
    % actual mask value as well as the solver; a workspace-only override can
    % leave the previously initialized network at its original sample time.
    input=input.setModelParameter('FixedStep',num2str(power_step,17));
    input=input.setBlockParameter([mdl '/powergui'],'SampleTime',num2str(power_step,17));
end
vars=struct('T_stop',s.stop_s,'capture_start_s',s.stop_s-0.2, ...
    'grid_cfg',s.grid_cfg,'profile_cfg',s.profile_cfg,'Ts_power',power_step);
pwm=a.pwm_cfg;pwm(2)=power_step;vars.pwm_cfg=pwm;
names=fieldnames(vars);
for k=1:numel(names),input=input.setVariable(names{k},vars.(names{k}),'Workspace',mdl);end
timer=tic;out=sim(input);elapsed=toc(timer);
[t,x]=unpack(out.get('inverter_log'));
[tf,xf]=unpack(out.get('inverter_fast_log'));
assert(size(x,2)==26 && size(xf,2)==14,'INV:LogShape','Unexpected log width.');
assert(all(isfinite(x(:))) && all(isfinite(xf(:))),'INV:Finite','Nonfinite waveform.');
if strcmp(model_type,'switching'),dt=a.Ts_log_s;else,dt=a.Ts_average_s;end
ticks=round(tf/dt);first=round((s.stop_s-0.2)/dt);last=round(s.stop_s/dt)-1;
keep=ticks>=first & ticks<=last;tf=tf(keep);xf=xf(keep,:);ticks=ticks(keep);
assert(numel(ticks)==last-first+1 && ticks(1)==first && ticks(end)==last && ...
    all(diff(ticks)==1),'INV:Window','Missing samples or repeated final endpoint.');
f=s.grid_cfg(2);
if s.stop_s-0.2>=s.grid_cfg(4),f=s.grid_cfg(3);end
m=inverter_power_metrics(tf,xf(:,5),xf(:,2),f);
v_rms_target=s.grid_cfg(1);
if s.stop_s-0.2>=s.grid_cfg(9),v_rms_target=s.grid_cfg(8);end
power_target=s.profile_cfg(1);
if s.stop_s-0.2>=s.profile_cfg(3),power_target=s.profile_cfg(2);end
truth=s.grid_cfg(5)+2*pi*(s.grid_cfg(2)*t+ ...
    (s.grid_cfg(3)-s.grid_cfg(2))*max(t-s.grid_cfg(4),0))+ ...
    s.grid_cfg(6)*double(t>=s.grid_cfg(7));
phase_error=atan2(sin(x(:,8)-truth),cos(x(:,8)-truth))*180/pi;
frequency_truth=s.grid_cfg(2)+(s.grid_cfg(3)-s.grid_cfg(2))*double(t>=s.grid_cfg(4));
frequency_error=x(:,9)-frequency_truth;
tail=t>=s.stop_s-0.2 & t<s.stop_s;
m.Model=model_type;m.Case=s.name;m.Runtime_s=elapsed;
m.PowerTarget_W=power_target;m.PowerError_percent=100*(m.ActivePower_W-power_target)/power_target;
m.PeakInverterCurrent_A=max(x(:,23));m.PeakGridCurrent_A=max(x(:,24));
m.Fault=max(x(:,25));m.ShootThrough=max(x(:,26));
m.CurrentTrackingRMSE_A=sqrt(mean((x(tail,2)-x(tail,16)).^2));
m.MaxPhaseError_deg=max(abs(phase_error(tail)));
m.MaxFrequencyError_Hz=max(abs(frequency_error(tail)));
m.SaturationFraction=mean(x(tail,20));
m.MaxModulation=max(abs(x(:,15)));
m.RecoveryConfirmed_s=NaN;
% Recovery uses a trailing 20-ms RMS tracking error, not an instantaneous
% peak threshold that repeatedly rejects narrow steady deadtime residuals.
tracking_rms=sqrt(movmean((x(:,2)-x(:,16)).^2,[round(0.02/a.Ts_control_s)-1,0]));
good=abs(phase_error)<1 & abs(frequency_error)<0.1 & tracking_rms<0.15 & ...
    abs(x(:,21)-power_target)<1 & x(:,25)==0;
if isfinite(s.event_s)
    start=find(t>=s.event_s,1);dwell=round(0.04/a.Ts_control_s);
    confirmed=movsum(double(good(start:end)),[dwell,0])>=dwell+1;
    j=find(confirmed,1);
    if ~isempty(j),m.RecoveryConfirmed_s=t(start+j-1)-s.event_s;end
end
recovery_ok=~isfinite(s.event_s) || (isfinite(m.RecoveryConfirmed_s) && m.RecoveryConfirmed_s<=0.35);
m.Pass=abs(m.PowerError_percent)<2 && m.TruePF>0.99 && m.THD40_percent<5 && ...
    m.BroadbandDistortion_percent<5 && abs(m.Vrms_V-v_rms_target)<0.01 && ...
    m.MaxPhaseError_deg<1 && m.MaxFrequencyError_Hz<0.1 && ...
    m.Fault==0 && m.ShootThrough==0 && m.PeakInverterCurrent_A<a.fast_i1_trip_A && ...
    m.PeakGridCurrent_A<a.fast_ig_trip_A && m.MaxModulation<=a.modulation_limit+1e-10 && recovery_ok;
r=struct('name',s.name,'model',model_type,'time',t,'data',x, ...
    'fast_time',tf,'fast_data',xf,'phase_error_deg',phase_error, ...
    'frequency_error_Hz',frequency_error,'metrics',m,'scenario',s,'parameters',a, ...
    'power_step_s',power_step,'log_step_s',dt);
fprintf('%s/%s pass=%d P=%.3f W PF=%.7f THD40=%.3f%% broadband=%.3f%% recovery=%.4f s peakI1=%.3f A [%.1fs]\n', ...
    model_type,s.name,m.Pass,m.ActivePower_W,m.TruePF,m.THD40_percent, ...
    m.BroadbandDistortion_percent,m.RecoveryConfirmed_s,m.PeakInverterCurrent_A,elapsed);
end
function [t,x]=unpack(v)
t=v.Time(:);x=squeeze(v.Data);
if size(x,1)~=numel(t),x=x';end
end
