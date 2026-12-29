function y = boost_pwm(t, duty, i_raw, vbus, cfg)
%BOOST_PWM Fine-step leading-edge boost PWM with latched fast protection.
%#codegen
% Call at Ts_power starting at t = 0. cfg = [fsw; Ts_power; Itrip; Vtrip].
% For 50 kHz and 0.2 us, N = 100. Integer phase avoids floating mod(t,Tpwm)
% drift. Mid-bin carrier values are 0.005, 0.015, ..., 0.995.
% y = [gate; carrier; fault], with gate/fault represented by 0 or 1 doubles.
% A current/voltage trip disables the gate on this very fast-step call and
% remains latched until t = 0. The circuit may still conduct via its diode.

persistent fault_latched
if isempty(fault_latched)
    fault_latched = 0;
end
if t == 0
    fault_latched = 0;
end

points_per_period = max(1, round(1 / (cfg(1)*cfg(2))));
fast_tick = round(t / cfg(2));
phase = mod(fast_tick, points_per_period);
carrier = (phase + 0.5) / points_per_period;
if abs(i_raw) >= cfg(3) || vbus >= cfg(4)
    fault_latched = 1;
end
bounded_duty = max(0, min(1, duty));
gate = double(fault_latched == 0 && bounded_duty > carrier);
y = [gate; carrier; fault_latched];
end
