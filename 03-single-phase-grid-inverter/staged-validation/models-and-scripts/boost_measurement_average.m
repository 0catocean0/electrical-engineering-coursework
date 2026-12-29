function y = boost_measurement_average(t, raw, cfg)
%BOOST_MEASUREMENT_AVERAGE Completed PWM-period measurement averages.
%#codegen
% Execute every Ts_power, aligned to the PWM at t = 0.
% raw = [vin_V; vbus_V; iL_A].
% cfg = [Nsteps_per_PWM; Vin_initial; Vdc_initial; IL_initial].
% y is held at its three configured initial values for the first full PWM
% period. At each NEW period's first fast tick, publish the preceding N-point
% mean, then accumulate the new period. Thus no partial/current-period mean
% or switch-edge/valley sample is presented as a completed-period average.

persistent z
if isempty(z)
    z = zeros(9, 1);
end
% z: sums(1:3), sample count, held means(5:7), last time, initialized flag.
if t == 0 || z(9) == 0
    z(:) = 0;
    z(5) = cfg(2);
    z(6) = cfg(3);
    z(7) = cfg(4);
    z(8) = -1;
    z(9) = 1;
end

points_per_period = max(1, round(cfg(1)));
if t > z(8)
    if z(4) >= points_per_period
        z(5) = z(1) / points_per_period;
        z(6) = z(2) / points_per_period;
        z(7) = z(3) / points_per_period;
        z(1:4) = 0;
    end
    z(1) = z(1) + raw(1);
    z(2) = z(2) + raw(2);
    z(3) = z(3) + raw(3);
    z(4) = z(4) + 1;
    z(8) = t;
end
y = [z(5); z(6); z(7)];
end
