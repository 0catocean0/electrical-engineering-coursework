function y = sogi_pll(v_grid, reset, cfg)
% 离散 SOGI 锁相环的单步更新。
%#codegen
% 输入为采样网压，单位为伏。
% 相位和频率均由网压估计。
% cfg = [Ts; w0; Kp; Ki; kSOGI; wMin; wMax; minPeak; phase0;
%        internalLockPhaseRad; internalLockDwellSeconds].
% y = [theta_hat_rad; frequency_Hz; voltage_rms_V; normalized_q;
%      alpha_V; beta_V; internal_lock_flag].
% 输出相位与本次采样时刻 t[k] 对齐。
% 先输出当前估计，再存储下一拍相位。
%
% 当网压 v=A*sin(theta) 时，SOGI 输出约定如下。
% alpha ~= A*sin(theta), beta ~= -A*cos(theta).
% 鉴相量 q = alpha*cos(theta_hat) + beta*sin(theta_hat)。
% 原理参考 TI SPLL_1PH_SOGI 和 Imperix TN104。

persistent z
if isempty(z)
    % 使用常量初始化持久状态，适用于 MATLAB Function。
    z = zeros(10, 1);
end
% z：历史输入、正交分量、PI 积分、下一拍相位、频率和锁定计数。
if reset ~= 0
    z(:) = 0;
    z(8) = cfg(9);
    z(9) = cfg(2);
elseif z(9) <= 0
    z(8) = cfg(9);
    z(9) = cfg(2);
end

ts = cfg(1);
theta_now = z(8);
% 用上一拍限幅频率更新 SOGI 系数。
r = z(9) * ts;
k = cfg(5);
a0 = 4 + 2*k*r + r*r;
a1 = 2*r*r - 8;
a2 = 4 - 2*k*r + r*r;
alpha = (2*k*r*(v_grid-z(2)) - a1*z(3) - a2*z(4)) / a0;
beta = (k*r*r*(v_grid+2*z(1)+z(2)) - a1*z(5) - a2*z(6)) / a0;
amplitude = sqrt(alpha*alpha + beta*beta);
q = alpha*cos(theta_now) + beta*sin(theta_now);
d = alpha*sin(theta_now) - beta*cos(theta_now);
valid_voltage = amplitude >= cfg(8);

if valid_voltage
    detector = max(-1, min(1, q / max(amplitude, cfg(8))));
    candidate_integral = z(7) + cfg(4)*ts*detector;
    candidate_w = cfg(2) + cfg(3)*detector + candidate_integral;
    % 条件积分：限制会加深饱和的积分增量。
    deepens_upper = candidate_w > cfg(7) && detector > 0;
    deepens_lower = candidate_w < cfg(6) && detector < 0;
    if ~(deepens_upper || deepens_lower)
        z(7) = candidate_integral;
    end
else
    detector = 0;
end
w = max(cfg(6), min(cfg(7), cfg(2) + cfg(3)*detector + z(7)));

% 锁定标志由 PLL 的内部估计量生成。
% 要求 d 轴为正，以排除反相锁定。
if valid_voltage && abs(detector) <= sin(cfg(10)) && d > 0.90*amplitude
    z(10) = min(z(10)+1, ceil(cfg(11)/ts)+1);
else
    z(10) = 0;
end
locked = z(10) >= ceil(cfg(11)/ts)+1;
y = [theta_now; w/(2*pi); amplitude/sqrt(2); detector; alpha; beta; double(locked)];

z(2) = z(1);
z(1) = v_grid;
z(4) = z(3);
z(3) = alpha;
z(6) = z(5);
z(5) = beta;
z(8) = mod(theta_now + ts*w, 2*pi);
z(9) = w;
end
