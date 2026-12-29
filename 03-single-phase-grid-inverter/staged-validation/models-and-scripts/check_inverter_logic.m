function checks = check_inverter_logic()
%CHECK_INVERTER_LOGIC Assert PWM timing, fault handling and power metrics.
% Run this function in MATLAB after adding the simulation folder to the path.
% Uses the delivered controller/PWM/metrics functions and current parameters.
% No Simulink model is rebuilt or simulated. A failed assertion stops the
% check; returned fields are logical true only after their checks complete.

a = inverter_params();
checks = struct('PWMNonoverlapPassed', false, 'PWMDeadtimePassed', false, ...
    'PWMOvercurrentLatchPassed', false, 'PWMResetPassed', false, ...
    'ControllerFaultPassed', false, 'MetricsAnalyticPassed', false, ...
    'MetricsPhaseInvariantPassed', false, 'MetricsSignedPowerPassed', false, ...
    'RepeatedEndpointRejected', false, 'NonuniformSamplingRejected', false);

clear inverter_pwm inverter_controller

% Examine actual gate transitions for 10 ms, rather than trusting the
% inverter_pwm shoot_through diagnostic or counting only blank samples.
ts = a.Ts_power_s;
assert(ts > 0 && a.deadtime_s > 0, ...
    'INV:LogicTiming', 'Positive PWM sample time and deadtime are required.');
previous_gate = zeros(4, 1);
ever_on = false(4, 1);
last_off_time = -inf(4, 1);
turnon_count = zeros(4, 1);
opposite = [2; 1; 4; 3];
time_tolerance = max(1e-12, 1e-8 * ts);
for tick = 0:round(0.010 / ts)
    t = tick * ts;
    modulation = 0.85 * sin(2*pi*50*t + 0.17);
    output = inverter_pwm(t, modulation, 1, 1, a.pwm_cfg);
    gate = output(1:4);
    assert(all(gate == 0 | gate == 1) && output(6) == 0, ...
        'INV:LogicGateValues', 'Unexpected gate value or trip during normal PWM.');
    assert(gate(1)*gate(2) == 0 && gate(3)*gate(4) == 0 && output(7) == 0, ...
        'INV:LogicNonoverlap', 'Upper and lower devices conduct simultaneously.');

    falling = previous_gate == 1 & gate == 0;
    last_off_time(falling) = t;
    rising = previous_gate == 0 & gate == 1;
    for device = 1:4
        if rising(device)
            other = opposite(device);
            % The initial turn-on is allowed if the opposite device has
            % never conducted. Every subsequent commutation checks its
            % actual opposite-device turn-off time, including first use
            % of a lower device after its upper device has conducted.
            if ever_on(other)
                assert(isfinite(last_off_time(other)) && ...
                    t - last_off_time(other) + time_tolerance >= a.deadtime_s, ...
                    'INV:LogicDeadtime', 'A gate turns on before the required deadtime.');
            end
            turnon_count(device) = turnon_count(device) + 1;
        end
    end
    ever_on = ever_on | gate == 1;
    previous_gate = gate;
end
assert(all(turnon_count > 1), ...
    'INV:LogicPWMExercise', 'The PWM timing test did not exercise every device.');
checks.PWMNonoverlapPassed = true;
checks.PWMDeadtimePassed = true;

% Exercise both current channels and prove that clearing the measured
% overcurrent alone does not clear the latch. t=0 is the explicit reset.
normal = inverter_pwm(0, 0.2, 0, 0, a.pwm_cfg);
assert(normal(6) == 0 && any(normal(1:4) == 1), ...
    'INV:LogicPWMReset', 'Initial PWM reset did not enable normal switching.');
tripped = inverter_pwm(ts, 0.2, a.fast_i1_trip_A + 1, 0, a.pwm_cfg);
assert(tripped(6) == 1 && all(tripped(1:4) == 0), ...
    'INV:LogicInverterOvercurrent', 'Inverter-side overcurrent did not block all gates.');
latched = inverter_pwm(2*ts, 0.2, 0, 0, a.pwm_cfg);
assert(latched(6) == 1 && all(latched(1:4) == 0), ...
    'INV:LogicPWMLatch', 'The overcurrent latch cleared without reset.');
reset_output = inverter_pwm(0, 0.2, 0, 0, a.pwm_cfg);
assert(reset_output(6) == 0 && any(reset_output(1:4) == 1), ...
    'INV:LogicPWMReset', 't=0 did not reset the overcurrent latch.');
tripped = inverter_pwm(ts, 0.2, 0, a.fast_ig_trip_A + 1, a.pwm_cfg);
assert(tripped(6) == 1 && all(tripped(1:4) == 0), ...
    'INV:LogicGridOvercurrent', 'Grid-side overcurrent did not block all gates.');
latched = inverter_pwm(2*ts, 0.2, 0, 0, a.pwm_cfg);
assert(latched(6) == 1 && all(latched(1:4) == 0), ...
    'INV:LogicPWMLatch', 'The grid-current trip did not remain latched.');
reset_output = inverter_pwm(0, 0.2, 0, 0, a.pwm_cfg);
assert(reset_output(6) == 0 && any(reset_output(1:4) == 1), ...
    'INV:LogicPWMReset', 'The final t=0 reset did not clear the trip.');
checks.PWMOvercurrentLatchPassed = true;
checks.PWMResetPassed = true;

% Fault handling must clear a nonzero controller reference, not only an
% already-zero startup reference. PWM implements the protection latch;
% this check concerns the controller's immediate response to its fault input.
measured = [100; 1.5; 1.7; a.Vdc_V];
phase = pi/3;
pll = [phase; 50; 220; 0; sqrt(2)*220*sin(phase); ...
    -sqrt(2)*220*cos(phase); 1];
inverter_controller(0, measured, pll, 700, a.controller_cfg, 0);
enabled_time = a.enable_time_s + 2*a.Ts_control_s;
for tick = 0:5
    normal_control = inverter_controller(enabled_time + tick*a.Ts_control_s, ...
        measured, pll, 700, a.controller_cfg, 0);
end
assert(normal_control(2) > 0 && normal_control(5) == 1, ...
    'INV:LogicControllerExercise', 'Controller fault test did not begin with a nonzero reference.');
fault_control = inverter_controller(enabled_time + 6*a.Ts_control_s, ...
    measured, pll, 700, a.controller_cfg, 1);
assert(fault_control(1) == 0 && fault_control(2) == 0 && ...
    fault_control(3) == -measured(2) && fault_control(5) == 0 && ...
    fault_control(4) == 0 && fault_control(7) == 0, ...
    'INV:LogicControllerFault', ...
    'Fault must mute modulation/reference, disable control and report the actual current error.');
checks.ControllerFaultPassed = true;

% Independent analytic signal: 10 complete 50-Hz periods, 1-us sampling,
% without the duplicate endpoint. The 20-kHz term is harmonic order 400,
% so THD40 excludes it while broadband distortion includes it.
sample_time = 1e-6;
frequency = 50;
samples = round(10 / (frequency * sample_time));
t = (0:samples-1).' * sample_time;
voltage_rms = 220;
fundamental_current_rms = 3;
lag = 0.2;
dc = 0.01;
theta = 2*pi*frequency*t + 0.37;
vg = sqrt(2)*voltage_rms*sin(theta);
ig = sqrt(2)*fundamental_current_rms * (sin(theta-lag) ...
    + 0.03*sin(3*theta+0.3) + 0.04*cos(5*theta-0.1) ...
    + 0.02*sin(2*pi*20e3*t+0.21)) + dc;
metrics = inverter_power_metrics(t, vg, ig, frequency);
expected_irms = sqrt(fundamental_current_rms^2 * ...
    (1 + 0.03^2 + 0.04^2 + 0.02^2) + dc^2);
expected_power = voltage_rms * fundamental_current_rms * cos(lag);
expected_pf = expected_power / (voltage_rms * expected_irms);
expected_thd = 100*sqrt(0.03^2 + 0.04^2);
expected_broadband = 100*sqrt(0.05^2 + 0.02^2);
actual = [metrics.Vrms_V; metrics.Irms_A; metrics.ActivePower_W; ...
    metrics.TruePF; metrics.FundamentalCurrentRms_A; metrics.DisplacementPF; ...
    metrics.THD40_percent; metrics.BroadbandDistortion_percent; metrics.DCcurrent_A];
expected = [voltage_rms; expected_irms; expected_power; expected_pf; ...
    fundamental_current_rms; cos(lag); expected_thd; expected_broadband; dc];
assert(max(abs(actual - expected)) < 1e-8, ...
    'INV:LogicMetricsAnalytic', 'Power or distortion metrics differ from analytic values.');
assert(isequal(metrics.harmonic_orders, (1:40).') && ...
    numel(metrics.harmonic_rms_A) == 40 && ...
    abs(metrics.harmonic_rms_A(1)-3) < 1e-9 && ...
    abs(metrics.harmonic_rms_A(3)-0.09) < 1e-9 && ...
    abs(metrics.harmonic_rms_A(5)-0.12) < 1e-9, ...
    'INV:LogicHarmonicIndex', 'Harmonic indexing or RMS amplitude scaling is incorrect.');
checks.MetricsAnalyticPassed = true;

% A different window time origin and waveform phase must preserve metrics.
shifted_time = t + 0.0137;
shifted_phase = theta + 1.13;
shifted_voltage = sqrt(2)*voltage_rms*sin(shifted_phase);
shifted_current = sqrt(2)*fundamental_current_rms * (sin(shifted_phase-lag) ...
    + 0.03*sin(3*shifted_phase+0.3) + 0.04*cos(5*shifted_phase-0.1) ...
    + 0.02*sin(2*pi*20e3*shifted_time+0.21)) + dc;
shifted = inverter_power_metrics(shifted_time, shifted_voltage, shifted_current, frequency);
assert(abs(shifted.ActivePower_W-expected_power) < 1e-8 && ...
    abs(shifted.TruePF-expected_pf) < 1e-10 && ...
    abs(shifted.DisplacementPF-cos(lag)) < 1e-10 && ...
    abs(shifted.THD40_percent-expected_thd) < 1e-8 && ...
    abs(shifted.BroadbandDistortion_percent-expected_broadband) < 1e-8, ...
    'INV:LogicMetricsPhase', 'Metrics depend on the FFT window phase or time origin.');
checks.MetricsPhaseInvariantPassed = true;

reversed = inverter_power_metrics(t, vg, -ig, frequency);
assert(abs(reversed.ActivePower_W+expected_power) < 1e-8 && ...
    abs(reversed.TruePF+expected_pf) < 1e-10 && ...
    abs(reversed.DisplacementPF+cos(lag)) < 1e-10 && ...
    abs(reversed.DCcurrent_A+dc) < 1e-10, ...
    'INV:LogicSignedPower', 'Power and power-factor signs must reverse with current direction.');
checks.MetricsSignedPowerPassed = true;

% Reject an otherwise valid signal window with its repeated endpoint added.
rejected = false;
try
    inverter_power_metrics([t; samples*sample_time], [vg; vg(1)], [ig; ig(1)], frequency);
catch problem
    if strcmp(problem.identifier, 'INV:MetricCycles')
        rejected = true;
    else
        rethrow(problem);
    end
end
assert(rejected, 'INV:LogicRepeatedEndpoint', 'A repeated period endpoint was accepted.');
checks.RepeatedEndpointRejected = true;

uneven_time = t;
uneven_time(round(samples/2)) = uneven_time(round(samples/2)) + 0.1*sample_time;
rejected = false;
try
    inverter_power_metrics(uneven_time, vg, ig, frequency);
catch problem
    if strcmp(problem.identifier, 'INV:MetricUniformTime')
        rejected = true;
    else
        rethrow(problem);
    end
end
assert(rejected, 'INV:LogicUnevenTime', 'A nonuniform measurement window was accepted.');
checks.NonuniformSamplingRejected = true;

clear inverter_pwm inverter_controller
end
