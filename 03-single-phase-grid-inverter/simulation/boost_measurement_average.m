function y = boost_measurement_average(t, raw, cfg)
% 计算已完成 PWM 周期的测量平均值。
%#codegen
% 每个功率步长执行一次，从 t=0 对齐 PWM。
% raw = [vin_V; vbus_V; iL_A].
% cfg = [Nsteps_per_PWM; Vin_initial; Vdc_initial; IL_initial].
% 首个 PWM 周期保持预设初值。
% 每个新周期的首个采样点输出上一周期的 N 点平均值。
% 随后开始累计新周期的采样。
% 输出始终采用完整周期平均值。

persistent z
if isempty(z)
    z = zeros(9, 1);
end
% 状态包含累计值、样本数、保持平均值、上一时刻和初始化标志。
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
