function checks = check_system_logic()
%CHECK_SYSTEM_LOGIC Deterministic supervisor and light-load skip checks.
% No Simulink model is run. Synthetic voltage measurements exercise the
% delivered supervisor at its actual 50-us call period. A PLL lock flag is
% supplied as a test input; no grid truth is added to the control interface.

q = system_params();
cfg = q.supervisor_cfg;
ts = cfg(1);
assert(abs(ts-50e-6)<1e-12, 'SYS:LogicTimebase', ...
    'These supervisor checks require the delivered 50-us call period.');
pll = [0; 50; 220; 0; 0; 0; 1];
power_command = 700;
close_time = NaN;
power_time = NaN;
stop_time = cfg(2)+cfg(8)+0.05;

% The measured voltage mismatch is a 5-V peak quadrature component. Check
% admission, near-zero closure and the separate post-close zero-power dwell.
for n = 0:ceil(stop_time/ts)
    t = n*ts;
    meas = synthetic_voltages(t, false);
    y = system_supervisor(t, meas, pll, power_command, cfg, 0);
    assert(y(4)==0, 'SYS:LogicUnexpectedTrip', ...
        'The healthy measured-voltage scenario unexpectedly tripped.');
    if y(2)>0 && ~isfinite(close_time)
        close_time = t;
        assert(abs(meas(2))<cfg(6) && abs(meas(3)-meas(2))<cfg(7), ...
            'SYS:LogicCloseVoltage', 'Grid admission did not occur near a matched zero crossing.');
    end
    if isfinite(close_time) && t-close_time<cfg(8)-1e-12
        assert(y(1)==0, 'SYS:LogicPostCloseDwell', ...
            'Power was admitted before the post-close zero-power dwell ended.');
    end
    if y(1)>0 && ~isfinite(power_time)
        power_time = t;
    end
end
assert(isfinite(close_time) && close_time>=cfg(2)-1e-12 && ...
    close_time<=cfg(2)+0.012, 'SYS:LogicAdmission', ...
    'Healthy admission must follow the earliest-close time near the next zero crossing.');
assert(isfinite(power_time) && power_time-close_time>=cfg(8)-1e-12 && ...
    power_time-close_time<=cfg(8)+ts+1e-12 && y(1)==power_command && y(3)==3, ...
    'SYS:LogicPowerAdmission', 'Healthy operation did not reach the expected admitted-power state.');

% A fault opens admission, removes power and latches the trip. Removing the
% fault input must not silently restart the converter; t=0 is its reset.
t = (ceil(stop_time/ts)+1)*ts;
y = system_supervisor(t, synthetic_voltages(t,false), pll, power_command, cfg, 1);
assert(y(1)==0 && y(2)==0 && y(3)==4 && y(4)==1, ...
    'SYS:LogicFaultShutdown', 'A fault did not remove grid admission and power.');
t = t+ts;
y = system_supervisor(t, synthetic_voltages(t,false), pll, power_command, cfg, 0);
assert(y(1)==0 && y(2)==0 && y(3)==4 && y(4)==1, ...
    'SYS:LogicFaultLatch', 'The system trip did not remain latched.');
y = system_supervisor(0, synthetic_voltages(0,false), pll, power_command, cfg, 0);
assert(y(1)==0 && y(2)==0 && y(3)==0 && y(4)==0, ...
    'SYS:LogicReset', 'An explicit t=0 reset did not clear the latched trip.');

% Anti-phase voltages cross zero together every 10 ms. They must never pass
% the filtered mean-square mismatch qualification, despite those crossings.
for n = 0:ceil((cfg(2)+0.20)/ts)
    t = n*ts;
    y = system_supervisor(t, synthetic_voltages(t,true), pll, power_command, cfg, 0);
    assert(y(1)==0 && y(2)==0 && y(4)==0, ...
        'SYS:LogicAntiphase', 'Coincident zeros of anti-phase voltages incorrectly admitted the grid.');
end

% At zero requested current the CCM feedforward must not continue charging
% an unloaded 400-V bus. This is an instantaneous 400-V-reference check,
% distinct from the real startup ramp and from a physical power-stage test.
bcfg = q.boost.controller_cfg;
bcfg(4) = 0;
y = system_boost_controller(0, [100;400;0], bcfg, 0);
assert(y(1)==0 && y(2)<0.15 && y(3)==400 && y(8)==0, ...
    'SYS:LogicNoLoadSkip', 'No-load pulse skipping did not stop the duty command.');

% The voltage outer loop updates only every Ts_v. Advance through a complete
% outer-loop interval before checking positive current/duty on undervoltage.
outer_steps = max(1, round(bcfg(2)/bcfg(1)));
for n = 1:outer_steps
    y = system_boost_controller(n*bcfg(1), [100;390;0], bcfg, 0);
end
assert(y(1)>0 && y(1)<=bcfg(14) && y(2)>0 && y(2)<=bcfg(12) && y(8)==0, ...
    'SYS:LogicSkipRecovery', 'Pulse skipping incorrectly kept an undervoltage bus permanently disabled.');

% Every Boolean is assigned only after the assertions above have succeeded.
checks = struct('SupervisorAdmissionPassed',true, ...
    'SupervisorPostCloseDwellPassed',true, ...
    'SupervisorFaultLatchPassed',true,'SupervisorResetPassed',true, ...
    'SupervisorAntiphaseRejected',true,'BoostNoLoadSkipPassed',true, ...
    'BoostSkipRecoveryPassed',true);
fprintf('System supervisor and light-load pulse-skip logic checks passed.\n');
end

function meas = synthetic_voltages(t, antiphase)
angle = 2*pi*50*t;
vg = sqrt(2)*220*sin(angle);
if antiphase
    node = -vg;
else
    node = vg-5*cos(angle);
end
meas = [400;vg;node];
end
