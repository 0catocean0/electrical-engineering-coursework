function y = boost_pwm(t, duty, i_raw, vbus, cfg)
% Boost 升压级的 PWM 和快速故障锁存。
%#codegen
% 从 t=0 每个功率步调用，参数依次为开关频率、功率步长、电流和电压保护阈值。
% 每周期采样点数由开关周期除以功率步长得到。
% 用整数计数生成载波，避免浮点取余漂移。
% 输出门极信号、载波和故障标志，逻辑量用 0 或 1 表示。
% 过流或过压时立即关闭门极。
% 故障锁存到仿真重新启动，二极管仍可能导通。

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
