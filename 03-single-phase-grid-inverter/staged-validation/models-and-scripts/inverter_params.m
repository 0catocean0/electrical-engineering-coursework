function a = inverter_params()
%INVERTER_PARAMS Independent 400-V full-bridge/LCL stage, SI units.
p = init_params();
a.L1_H = 2e-3;
a.R1_ohm = 0.10;
a.L2_H = 1e-3;
a.R2_ohm = 0.10;
a.C_F = 4.7e-6;
a.Rd_ohm = 4.7; % Series resistor in the shunt capacitor branch.
a.Ron_ohm = 0.03;
a.Vdc_V = 400;
a.switching_Hz = 20e3;
a.Ts_control_s = 50e-6;
a.Ts_power_s = 0.125e-6;
a.Ts_average_s = 5e-6;
a.Ts_log_s = 1e-6;
a.deadtime_s = 0.5e-6;
a.Kp_V_per_A = 12;
a.Kr_V_per_A = 200;
a.resonant_bandwidth_rad_s = 2*pi*5;
a.modulation_limit = 0.95;
a.enable_time_s = 0.25;
a.power_slew_W_per_s = 700/0.15;
a.fast_i1_trip_A = 12;
a.fast_ig_trip_A = 10;
a.stop_s = 1.2;
a.pll_cfg = p.pll_cfg;
a.pll_cfg(1) = a.Ts_control_s;
a.grid_cfg = [220;50;50;10;0;0;10;220;10];
% [P0;P1;tP;Vdc0;Vdc1;tVdc]. Grid truth is not fed to controller.
a.profile_cfg = [700;700;10;400;400;10];
a.controller_cfg = [a.Ts_control_s;a.Kp_V_per_A;a.Kr_V_per_A; ...
    a.resonant_bandwidth_rad_s;a.modulation_limit;a.enable_time_s; ...
    a.power_slew_W_per_s;a.L1_H+a.L2_H;a.R1_ohm+a.R2_ohm; ...
    a.fast_i1_trip_A;a.fast_ig_trip_A;2*a.deadtime_s*a.switching_Hz;0.35;a.C_F];
a.plant_cfg = [a.L1_H;a.R1_ohm;a.L2_H;a.R2_ohm;a.C_F;a.Rd_ohm;2*a.Ron_ohm];
a.pwm_cfg = [a.switching_Hz;a.Ts_power_s;a.deadtime_s; ...
    a.fast_i1_trip_A;a.fast_ig_trip_A];
a.resonance_Hz = sqrt((a.L1_H+a.L2_H)/(a.L1_H*a.L2_H*a.C_F))/(2*pi);
end
