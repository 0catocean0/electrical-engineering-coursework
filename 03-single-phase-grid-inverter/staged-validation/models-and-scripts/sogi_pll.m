function y = sogi_pll(v_grid, reset, cfg)
%SOGI_PLL One discrete SOGI-PLL update, suitable for a MATLAB Function block.
%#codegen
% Input v_grid is the sampled voltage in V. No reference phase or frequency
% from the test signal generator is available to this algorithm.
% cfg = [Ts; w0; Kp; Ki; kSOGI; wMin; wMax; minPeak; phase0;
%        internalLockPhaseRad; internalLockDwellSeconds].
% y = [theta_hat_rad; frequency_Hz; voltage_rms_V; normalized_q;
%      alpha_V; beta_V; internal_lock_flag].
% theta_hat is aligned with the CURRENT input sample t[k]. Only after this
% output is formed is theta[k+1] stored. This avoids a one-sample advance.
%
% Standard SOGI convention for v = A*sin(theta):
% alpha ~= A*sin(theta), beta ~= -A*cos(theta).
% Thus q = alpha*cos(theta_hat) + beta*sin(theta_hat) has the required sign.
% Sources: TI SPLL_1PH_SOGI and Imperix TN104 (see README).

persistent z
if isempty(z)
    % Constant-only initialization is compatible with MATLAB Function codegen.
    z = zeros(10, 1);
end
% z: u1,u2,alpha1,alpha2,beta1,beta2,PI_integral,theta_next,w_prev,lock_count.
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
% Previous limited frequency breaks any algebraic loop in adaptation.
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
    % Conditional integration: inhibit only increments deepening saturation.
    deepens_upper = candidate_w > cfg(7) && detector > 0;
    deepens_lower = candidate_w < cfg(6) && detector < 0;
    if ~(deepens_upper || deepens_lower)
        z(7) = candidate_integral;
    end
else
    detector = 0;
end
w = max(cfg(6), min(cfg(7), cfg(2) + cfg(3)*detector + z(7)));

% This flag is an internal estimate, not the reference-based test verdict.
% The positive d condition excludes the 180-degree anti-phase ambiguity.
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
