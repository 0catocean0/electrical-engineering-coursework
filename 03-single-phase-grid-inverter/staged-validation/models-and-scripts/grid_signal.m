function y = grid_signal(t, cfg)
%GRID_SIGNAL Deterministic adjustable grid voltage for the independent test.
%#codegen
% cfg = [Vrms0; f0; f1; t_frequency; phase0; phase_jump; t_phase;
%        Vrms1; t_voltage]. Frequency changes preserve phase continuity.
% y = [voltage_V; true_phase_rad; true_frequency_Hz; true_rms_V; reset].
% True quantities are used ONLY by test instrumentation, not by the PLL.

theta = cfg(5) + 2*pi*(cfg(2)*t + (cfg(3)-cfg(2))*max(t-cfg(4), 0));
if t >= cfg(7)
    theta = theta + cfg(6);
end
frequency = cfg(2);
if t >= cfg(4)
    frequency = cfg(3);
end
vrms = cfg(1);
if t >= cfg(9)
    vrms = cfg(8);
end
y = [sqrt(2)*vrms*sin(theta); mod(theta,2*pi); frequency; vrms; double(t == 0)];
end
