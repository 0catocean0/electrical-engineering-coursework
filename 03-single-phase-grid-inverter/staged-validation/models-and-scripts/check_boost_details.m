function checks = check_boost_details()
%CHECK_BOOST_DETAILS Numerical convergence, safety logic and standalone run.
root=fileparts(mfilename('fullpath'));
p=init_params();b=p.boost;
outdir=fullfile(root,'results_boost');
if ~isfolder(outdir),mkdir(outdir);end
build_boost_test('switching');
mdl='boost_switching_test';

% Hardware-independent checks of the actual delivered fast protection code.
clear boost_pwm boost_controller boost_measurement_average
a=boost_pwm(0,0.5,0,100,b.pwm_cfg);
assert(a(1)==1 && a(3)==0,'BOOST:SafetyStart','PWM reset failed.');
a=boost_pwm(b.Ts_power_s,0.5,14.01,100,b.pwm_cfg);
assert(a(1)==0 && a(3)==1,'BOOST:Overcurrent','Fast overcurrent failed.');
a=boost_pwm(2*b.Ts_power_s,0.5,0,100,b.pwm_cfg);
assert(a(1)==0 && a(3)==1,'BOOST:TripLatch','Trip did not remain latched.');
a=boost_pwm(0,0.5,0,100,b.pwm_cfg);
assert(a(3)==0,'BOOST:TripReset','Explicit reset failed.');
a=boost_pwm(b.Ts_power_s,0.5,0,430.01,b.pwm_cfg);
assert(a(1)==0 && a(3)==1,'BOOST:Overvoltage','Fast overvoltage failed.');
boost_controller(0,[100;100;0],b.controller_cfg,0);
c=boost_controller(b.Ts_control_s,[100;100;0],b.controller_cfg,1);
assert(c(1)==0 && c(2)==0 && c(8)==1,'BOOST:ControllerTrip','Controller trip failed.');
c=boost_controller(2*b.Ts_control_s,[100;100;0],b.controller_cfg,0);
assert(c(8)==1,'BOOST:ControllerLatch','Controller trip did not latch.');
c=boost_controller(0,[100;100;0],b.controller_cfg,0);
assert(c(8)==0,'BOOST:ControllerReset','Controller reset failed.');
for n=0:99
    a=boost_measurement_average(n*b.Ts_power_s,[100;200;5],b.sensor_cfg);
end
assert(a(2)==100,'BOOST:PartialAverage','An incomplete cycle was published.');
a=boost_measurement_average(100*b.Ts_power_s,[100;200;5],b.sensor_cfg);
assert(max(abs(a-[100;200;5]))<1e-10,'BOOST:CycleAverage','Cycle averaging failed.');
% Regression for a floating enable edge that missed PWM phase zero.
cycle_points=round(1/(b.switching_Hz*b.Ts_power_s));
synthetic_ticks=(1:100*cycle_points-1).';
[trimmed_time,trimmed_ticks]=boost_trim_cycles(synthetic_ticks*b.Ts_power_s, ...
    synthetic_ticks,b.switching_Hz,b.Ts_power_s,100*cycle_points*b.Ts_power_s);
assert(numel(trimmed_time)==99*cycle_points && trimmed_ticks(1)==cycle_points && ...
    trimmed_ticks(end)==100*cycle_points-1,'BOOST:TrimRegression','Partial-cycle regression failed.');

% Two warm-state numerical probes; these do not represent startup tests.
% A preset 400-V capacitor shortens convergence checking without repeating
% every startup. It is explicitly separate from the Vin-precharged cases.
probe=cell(2,1);
steps=[b.Ts_power_s,b.Ts_power_s/2];
for index=1:2
    step=steps(index);
    controller=b.controller_cfg;controller(5)=400;
    values=struct('Ts_power',step,'T_stop',0.30,'capture_start_s',0.298, ...
        'profile_cfg',[100;100;1e6;100;1e6;1;1;1e6], ...
        'Vin_initial',100,'Vdc_initial',400,'IL_initial',0,'load_initial',1, ...
        'duty_initial',0,'controller_cfg',controller, ...
        'sensor_cfg',[round(b.Ts_control_s/step);100;400;0], ...
        'pwm_cfg',[b.switching_Hz;step;b.fast_current_trip_A;b.overvoltage_trip_V]);
    input=Simulink.SimulationInput(mdl);
    fields=fieldnames(values);
    for j=1:numel(fields)
        input=input.setVariable(fields{j},values.(fields{j}),'Workspace',mdl);
    end
    output=sim(input);
    log_data=output.get('boost_switch_log');
    t=log_data.Time;x=squeeze(log_data.Data);
    if size(x,1)~=numel(t),x=x.';end
    [t,x]=boost_trim_cycles(t,x,b.switching_Hz,step,0.30);
    points=round(1/(b.switching_Hz*step));
    cycles=floor(size(x,1)/points);
    ic=reshape(x(1:points*cycles,3),points,cycles);
    probe{index}=struct('step_s',step,'bus_mean_V',mean(x(:,2)), ...
        'bus_ripple_Vpp',max(x(:,2))-min(x(:,2)), 'current_mean_A',mean(x(:,3)), ...
        'current_cycle_ripple_App',mean(max(ic,[],1)-min(ic,[],1)), ...
        'input_power_W',mean(x(:,1).*x(:,3)),'output_power_W',mean(x(:,2).*x(:,4)), ...
        'gate_duty',mean(x(:,6)),'time',t,'data',x);
    assert(max(abs(diff(t)-step))<1e-10,'BOOST:ProbeTimebase','Probe did not use requested step.');
    assert(all(isfinite(x(:))) && max(x(:,9))==0 && mean(x(:,2))>392 && mean(x(:,2))<408 && ...
        mean(x(:,3))>6 && mean(x(:,3))<9 && mean(x(:,2).*x(:,4))>650 && ...
        mean(x(:,2).*x(:,4))<750 && mean(x(:,6))>0.70 && mean(x(:,6))<0.80, ...
        'BOOST:ProbeOperatingPoint','A convergence probe is not in the intended powered operating state.');
end
coarse=probe{1};fine=probe{2};
checks=struct('BaseStep_s',steps(1),'FineStep_s',steps(2), ...
    'BusMeanChange_percent',100*abs(coarse.bus_mean_V-fine.bus_mean_V)/fine.bus_mean_V, ...
    'CurrentMeanChange_percent',100*abs(coarse.current_mean_A-fine.current_mean_A)/abs(fine.current_mean_A), ...
    'CurrentRippleChange_percent',100*abs(coarse.current_cycle_ripple_App-fine.current_cycle_ripple_App)/max(abs(fine.current_cycle_ripple_App),eps), ...
    'BusRippleChange_percent',100*abs(coarse.bus_ripple_Vpp-fine.bus_ripple_Vpp)/max(abs(fine.bus_ripple_Vpp),eps), ...
    'ProtectionLogicPassed',true,'StandalonePassed',false);
assert(checks.BusMeanChange_percent<0.2 && checks.CurrentMeanChange_percent<1 && ...
    checks.CurrentRippleChange_percent<5 && checks.BusRippleChange_percent<10, ...
    'BOOST:Convergence','Step-halving criteria failed; probes were not equivalent.');
save(fullfile(outdir,'step_convergence.mat'),'probe','checks');

% Saved native model must run from its own stored parameters/code only.
close_system(mdl,0);
old_path=path;old_dir=pwd;
cleaner=onCleanup(@() restore(old_path,old_dir));
isolation_dir=fullfile(outdir,'standalone_check');
if ~isfolder(isolation_dir),mkdir(isolation_dir);end
cd(isolation_dir);rmpath(root);
assert(isempty(which('boost_controller')) && isempty(which('init_params')), ...
    'BOOST:Isolation','Project functions remain visible during isolation test.');
load_system(fullfile(root,[mdl '.slx']));
output=sim(mdl,'ReturnWorkspaceOutputs','on');
log_data=output.get('boost_log');
t=log_data.Time;x=squeeze(log_data.Data);
if size(x,1)~=numel(t),x=x.';end
assert(all(isfinite(x(:))) && max(x(:,14))==0 && max(x(:,16))==0, ...
    'BOOST:StandaloneSafety','Default standalone run failed.');
boundaries=[0,0.9,1.25,1.6];ends=[0.9,1.25,1.6,2];
for n=1:numel(boundaries)
    if n==1,begin=b.test_startup_s;else,begin=boundaries(n)+b.test_recovery_s;end
    window=t>=begin & t<ends(n);
    assert(any(window) && all(abs(x(window,18)-400)<=b.test_voltage_tolerance_V), ...
        'BOOST:StandaloneVoltage','Default combined disturbance case failed.');
end
checks.StandalonePassed=true;
save(fullfile(isolation_dir,'interactive_results.mat'),'t','x');
save(fullfile(outdir,'boost_additional_checks.mat'),'checks','probe');
writetable(struct2table(checks),fullfile(outdir,'additional_checks.csv'));
print(['-s' mdl],'-dpng','-r100',fullfile(outdir,'boost_control_model.png'));
print(['-s' mdl '/Boost_power_stage'],'-dpng','-r120',fullfile(outdir,'boost_power_circuit.png'));
fprintf('BOOST SAFETY, STEP CONVERGENCE AND STANDALONE CHECKS PASSED.\n');
disp(checks);
end

function restore(old_path,old_dir)
cd(old_dir);path(old_path);
end
