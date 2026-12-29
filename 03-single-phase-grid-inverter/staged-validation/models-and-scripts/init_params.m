function p = init_params()
%INIT_PARAMS Shared SI-unit parameters for the inverter course project.
%   P = INIT_PARAMS returns a structure without modifying the base workspace.
%   Independent PLL and Boost-stage parameters are defined here.
%   Independent full-bridge/LCL parameters are in inverter_params.m.

p.ratings.vin_nominal_V = 100;
p.ratings.vin_range_V = [90, 110];
p.ratings.vdc_reference_V = 400;
p.ratings.grid_rms_V = 220;
p.ratings.grid_frequency_Hz = 50;
p.ratings.output_power_W = 700;
p.ratings.grid_rms_current_A = 700 / 220;
p.ratings.grid_peak_current_A = sqrt(2) * 700 / 220;
p.ratings.power_factor_min = 0.99;
p.ratings.current_thd_max_percent = 5;
p.ratings.efficiency_min = 0.90;

% Project timing choices; stage-specific settings are in inverter_params.m.
p.timing.boost_switching_Hz = 50e3;
p.timing.bridge_switching_Hz = 20e3;
p.timing.pll_sample_s = 50e-6;
p.timing.power_solver_initial_s = 0.5e-6;

% The PLL uses a sine convention: v_grid = V_peak * sin(theta_grid).
% A normalized detector gives approximately unit gain near phase lock.
p.pll.nominal_frequency_Hz = 50;
p.pll.sogi_gain = sqrt(2);
p.pll.damping_ratio = 1 / sqrt(2);
p.pll.natural_frequency_Hz = 20;
wn = 2 * pi * p.pll.natural_frequency_Hz;
p.pll.kp_rad_per_s = 2 * p.pll.damping_ratio * wn;
p.pll.ki_rad_per_s2 = wn^2;
p.pll.frequency_limits_Hz = [40, 60];
p.pll.minimum_voltage_peak_V = 0.10 * sqrt(2) * p.ratings.grid_rms_V;
p.pll.initial_phase_rad = 0;
p.pll.internal_lock_phase_rad = pi / 180;
p.pll.internal_lock_dwell_s = 0.04;

% Tuning targets for this stage, not additional course assessment criteria.
p.test.phase_tolerance_deg = 1;
p.test.frequency_tolerance_Hz = 0.1;
p.test.voltage_tolerance_percent = 1;
p.test.lock_dwell_s = 0.04;
p.test.maximum_settling_s = 0.30;
p.test.final_window_s = 0.20;
p.test.event_time_s = 0.50;
p.test.stop_time_s = 1.40;
p.test.initial_grid_phase_rad = pi / 6;

% Packed constant input to the MATLAB Function. See sogi_pll.m for indexes.
p.pll_cfg = [p.timing.pll_sample_s; ...
    2 * pi * p.pll.nominal_frequency_Hz; ...
    p.pll.kp_rad_per_s; p.pll.ki_rad_per_s2; p.pll.sogi_gain; ...
    2 * pi * p.pll.frequency_limits_Hz(:); ...
    p.pll.minimum_voltage_peak_V; p.pll.initial_phase_rad; ...
    p.pll.internal_lock_phase_rad; p.pll.internal_lock_dwell_s];

% Default interactive case: frequency, phase, then amplitude disturbance.
% [Vrms0; f0; f1; t_frequency; phase0; phase_jump; t_phase; Vrms1; t_voltage]
p.grid_cfg = [220; 50; 51; 0.50; pi/6; 10*pi/180; 1.00; 231; 1.50];
p.interactive_stop_s = 2.0;

% Stage 2: independent Boost, 100 V -> 400 V, rated resistive load 700 W.
b.L_H = 1e-3;
b.inductor_R_ohm = 0.08;
b.C_F = 1000e-6;
b.capacitor_ESR_ohm = 0.05;
b.mosfet_Ron_ohm = 0.03;
b.diode_Ron_ohm = 0.001;
b.diode_Vf_V = 0.8;
b.load_switch_Ron_ohm = 0.001;
b.load_branch_R_ohm = 400^2/350;
b.switching_Hz = 50e3;
b.Ts_control_s = 20e-6;
b.Ts_voltage_s = 1e-3;
b.Ts_power_s = 0.2e-6;
b.soft_start_s = 0.60;
b.voltage_Kp_A_per_V = 0.32;
b.voltage_Ki_A_per_Vs = 15.8;
b.voltage_Kd_As_per_V = 0; % Explicit PID PI special case.
b.derivative_filter_s = 0.005;
b.current_Kp_V_per_A = 2*pi*1000*b.L_H;
b.current_Ki_V_per_As = 2*pi*1000*(b.inductor_R_ohm+0.75*b.mosfet_Ron_ohm);
b.current_reference_limit_A = 12;
b.fast_current_trip_A = 14;
b.overvoltage_trip_V = 430;
b.duty_limits = [0, 0.90];
b.ready_voltage_tolerance_V = 8;
b.ready_dwell_s = 0.04;
b.test_voltage_tolerance_V = 8;
b.test_ripple_limit_Vpp = 2;
b.test_recovery_s = 0.25;
b.test_startup_s = 0.85;
b.test_dwell_s = 0.04;
b.test_tail_s = 0.05;
b.capture_window_s = 0.002;
b.initial_vin_V = 100;
b.initial_vdc_V = 100; % Assumes a precharged capacitor, not zero-V cold start.
b.initial_current_A = 0;
b.interactive_stop_s = 2.0;
% [Vin0; Vin1; tVin1; Vin2; tVin2; load0; load1; tLoad].
b.profile_cfg = [100; 90; 0.9; 110; 1.25; 1; 0; 1.60];
b.controller_cfg = [b.Ts_control_s; b.Ts_voltage_s; 400; b.soft_start_s; ...
    b.initial_vdc_V; b.voltage_Kp_A_per_V; b.voltage_Ki_A_per_Vs; ...
    b.voltage_Kd_As_per_V; b.derivative_filter_s; ...
    b.current_Kp_V_per_A; b.current_Ki_V_per_As; ...
    b.current_reference_limit_A; b.duty_limits(:); ...
    b.fast_current_trip_A; b.overvoltage_trip_V; b.diode_Vf_V; ...
    b.ready_voltage_tolerance_V; b.ready_dwell_s];
b.pwm_cfg = [b.switching_Hz; b.Ts_power_s; b.fast_current_trip_A; b.overvoltage_trip_V];
b.sensor_cfg = [round(b.Ts_control_s/b.Ts_power_s); ...
    b.initial_vin_V; b.initial_vdc_V; b.initial_current_A];
b.plant_cfg = [b.L_H; b.inductor_R_ohm; b.C_F; b.capacitor_ESR_ohm; ...
    b.mosfet_Ron_ohm; b.diode_Ron_ohm; b.diode_Vf_V; ...
    b.load_branch_R_ohm; b.load_switch_Ron_ohm];
p.boost = b;
end
