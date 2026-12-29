function q = system_params()
%SYSTEM_PARAMS Real two-stage converter parameters, preserving stage files.
p=init_params();q.boost=p.boost;q.inverter=inverter_params();
q.Ts_power_s=0.125e-6;q.Ts_log_s=1e-6;q.Ts_state_s=50e-6;
q.stop_s=2.2;q.initial_vin_V=100;
q.boost.pwm_cfg(2)=q.Ts_power_s;
q.boost.sensor_cfg(1)=round(q.boost.Ts_control_s/q.Ts_power_s);
q.inverter.pwm_cfg(2)=q.Ts_power_s;
q.inverter.controller_cfg(6)=0; % Supervisor, not a fixed clock, admits power.
q.grid_cfg=[220;50;50;10;0;0;10;220;10];
% [P0;P1;tP;Vin0;Vin1;tVin1;Vin2;tVin2].
q.profile_cfg=[700;700;10;100;100;10;100;10];
% Ts,earliest close,bus lower/upper,ready dwell,grid-zero threshold,
% voltage match tolerance,post-close zero-power dwell,run undervoltage,OV.
q.supervisor_cfg=[50e-6;0.70;380;415;0.04;6;15;0.03;340;430];
q.extrema_cfg=[q.boost.L_H;q.boost.C_F;q.boost.capacitor_ESR_ohm; ...
    q.inverter.L1_H;q.inverter.L2_H;q.inverter.C_F;q.inverter.Rd_ohm; ...
    q.Ts_power_s;q.boost.inductor_R_ohm;q.inverter.R1_ohm;q.inverter.R2_ohm;0.001];
end
