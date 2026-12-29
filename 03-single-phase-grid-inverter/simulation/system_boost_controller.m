function y = system_boost_controller(t, meas, cfg, fast_fault)
% Boost 电压、电流双环控制，包含轻载停脉冲。
%#codegen
% 轻载断续导通时，占空比前馈可能继续给母线电容充电。
% 电流参考接近零且母线已达到软启动参考附近时，关闭脉冲。
% 快速故障保护独立执行。
y=boost_core(t,meas,cfg,fast_fault);
if y(8)==0 && y(2)<0.15 && meas(2)>y(3)-0.5
    y(1)=0;
end
end

function y = boost_core(t, meas, cfg, fast_fault)
% 执行离散电压外环和电感电流内环。
%#codegen
% 从 t=0 开始，每个电流控制周期调用一次。
% 输入是上一完整 PWM 周期的输入电压、母线电压和电感电流平均值。
% 占空比经一拍延迟进入 Boost PWM。
% cfg = [Ts_ctrl; Ts_v; Vtarget; Tsoft; Vin_initial; Kpv; Kiv; Kdv;
%        Tf_derivative; Kpi_VperA; Kii_VperAs; IrefMax; Dmin; Dmax;
%        Itrip; Vtrip; Vdiode; ReadyTol; ReadyDwell].
% y 依次输出占空比、电流参考、电压参考、电压误差、电流误差、
% 参考限幅、就绪和故障标志。
% 两个积分器采用条件积分抑制饱和。
% 微分作用在经一阶滤波的实测电压上。
% 当 Kdv=0 时，电压调节器采用 PI 形式。
% 故障锁存至仿真复位。
% 母线初值取预充电压。

persistent z
if isempty(z)
    z = zeros(10, 1);
end
% z：电压积分、电流积分、保持电流指令、滤波电压微分、
% 上一拍外环电压、故障、就绪计数、保持限幅标志、
% 初始化标志及上次外环更新拍号。
reset_now = t == 0 || z(9) == 0;
if reset_now
    z(:) = 0;
    z(5) = meas(2);
    z(9) = 1;
    z(10) = -1;
end

ts = cfg(1);
outer_steps = max(1, round(cfg(2) / ts));
outer_ts = outer_steps * ts;
control_tick = round(t / ts);
vin = meas(1);
vbus = meas(2);
iL = meas(3);

if cfg(4) > 0
    ramp_fraction = min(1, max(0, t / cfg(4)));
else
    ramp_fraction = 1;
end
vref = cfg(5) + (cfg(3) - cfg(5)) * ramp_fraction;
v_error = vref - vbus;

if fast_fault ~= 0 || abs(iL) >= cfg(15) || vbus >= cfg(16)
    z(6) = 1;
end

duty = 0;
iref = 0;
i_error = -iL;
ref_limited = 1;
ready = 0;
if z(6) == 0
    if mod(control_tick, outer_steps) == 0 && z(10) ~= control_tick
        if reset_now
            measured_slope = 0;
        else
            measured_slope = (vbus - z(5)) / outer_ts;
        end
        filter_time = max(0, cfg(9));
        filter_weight = outer_ts / (filter_time + outer_ts);
        z(4) = z(4) + filter_weight * (measured_slope - z(4));
        z(5) = vbus;
        z(10) = control_tick;

        integral_increment = cfg(7) * outer_ts * v_error;
        trial_integral = z(1) + integral_increment;
        trial_reference = cfg(6)*v_error + trial_integral - cfg(8)*z(4);
        deeper_upper = trial_reference > cfg(12) && integral_increment > 0;
        deeper_lower = trial_reference < 0 && integral_increment < 0;
        if ~(deeper_upper || deeper_lower)
            z(1) = trial_integral;
        end
        raw_reference = cfg(6)*v_error + z(1) - cfg(8)*z(4);
        z(3) = max(0, min(cfg(12), raw_reference));
        z(8) = double(raw_reference < 0 || raw_reference > cfg(12) || ...
            deeper_upper || deeper_lower);
    end

    iref = z(3);
    i_error = iref - iL;
    denominator = max(1, vbus + cfg(17));
    duty_feedforward = 1 - vin / denominator;
    integral_increment = cfg(11) * ts * i_error;
    trial_integral = z(2) + integral_increment;
    trial_duty = duty_feedforward + ...
        (cfg(10)*i_error + trial_integral) / denominator;
    deeper_upper = trial_duty > cfg(14) && integral_increment > 0;
    deeper_lower = trial_duty < cfg(13) && integral_increment < 0;
    if ~(deeper_upper || deeper_lower)
        z(2) = trial_integral;
    end
    raw_duty = duty_feedforward + (cfg(10)*i_error + z(2)) / denominator;
    duty = max(cfg(13), min(cfg(14), raw_duty));
    ref_limited = z(8);

    % 连续 N 个合格采样点覆盖 (N-1)*Ts。
    ready_samples = max(1, ceil(cfg(19) / ts) + 1);
    if ramp_fraction >= 1 && abs(vbus - cfg(3)) < cfg(18)
        z(7) = min(z(7) + 1, ready_samples);
    else
        z(7) = 0;
    end
    ready = double(z(7) >= ready_samples);
else
    % 保护触发后冻结积分器，新的仿真从复位开始。
    z(3) = 0;
    z(7) = 0;
    z(8) = 1;
end

y = [duty; iref; vref; v_error; i_error; ref_limited; ready; z(6)];
end
