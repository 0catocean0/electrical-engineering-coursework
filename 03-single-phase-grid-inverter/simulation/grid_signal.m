function y = grid_signal(t, cfg)
% 生成可设定幅值、频率和相位的电网电压。
%#codegen
% cfg = [Vrms0; f0; f1; t_frequency; phase0; phase_jump; t_phase;
%        Vrms1; t_voltage]。变频时保持相位连续。
% 输出电压、真实相位、真实频率、真实有效值和复位标志。
% 真实相位和频率供结果对比，PLL 输入为采样电压。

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
