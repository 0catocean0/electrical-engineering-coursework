function m = inverter_power_metrics(t, vg, ig, f)
% 从稳态记录计算带符号的有功功率、功率因数和电流失真。
% 时间序列等间隔采样，末尾去除重复端点。
% vg 是 PCC 电压，ig 是并网电流。
% 电流正方向为逆变器指向电网，f 取稳态实际基频。
% 建议选择十个整周期，
% 也接受其他正整数周期数。
%
% 有效值包含直流与全部采样频谱成分。
% 真功率因数为 mean(vg.*ig)/(Vrms*Irms)，位移功率因数只取基波相位差。
% 有功为正时表示向电网送电。
% THD40 计算第 2 至 40 次谐波的合成有效值与基波有效值之比。
% 宽带失真计算去除直流和基波后的剩余分量，
% 包含间谐波、开关残余量和噪声。
% 两种失真量各自输出。
%
% 采样率检查为第 40 次谐波留出奈奎斯特余量。
% 采样与降采样过程决定高频混叠水平。
% 应采用足够高的记录频率，必要时先滤波再降采样。
% 指标使用输入数据直接计算。

assert(isnumeric(t) && isnumeric(vg) && isnumeric(ig) && ...
    isvector(t) && isvector(vg) && isvector(ig) && ...
    isreal(t) && isreal(vg) && isreal(ig), ...
    'INV:MetricInputs', 'Time, voltage and current must be real numeric vectors.');
assert(isnumeric(f) && isscalar(f) && isreal(f) && isfinite(f) && f > 0, ...
    'INV:MetricFrequency', 'Fundamental frequency must be a positive finite scalar.');

t = double(t(:));
vg = double(vg(:));
ig = double(ig(:));
f = double(f);
count = numel(t);
assert(count == numel(vg) && count == numel(ig) && count >= 100, ...
    'INV:MetricLength', 'Inputs must have equal length and at least 100 samples.');
assert(all(isfinite(t)) && all(isfinite(vg)) && all(isfinite(ig)), ...
    'INV:MetricNonfinite', 'Time, voltage and current must contain no NaN or Inf.');

intervals = diff(t);
ts = mean(intervals);
assert(ts > 0 && all(intervals > 0), ...
    'INV:MetricTimeOrder', 'Sample times must be strictly increasing.');
assert(max(abs(intervals - ts)) <= max(1e-12, 1e-6 * ts), ...
    'INV:MetricUniformTime', 'The measurement window must be uniformly sampled.');

% 不重复记录端点时，N 个采样代表 N*Ts 的窗长。
cycles_exact = count * ts * f;
cycles = round(cycles_exact);
% 窗长可按最接近的采样点取整。
% 整周期窗的末尾不应额外保留一个端点。
cycle_tolerance = max(1e-8, 0.51 * ts * f);
assert(cycles >= 1 && abs(cycles_exact - cycles) <= cycle_tolerance, ...
    'INV:MetricCycles', ...
    'Use a complete integer-cycle window and exclude its repeated endpoint.');
assert(1 / ts >= 100 * f, ...
    'INV:MetricBandwidth', ...
    'Use at least 100 samples per fundamental cycle for the 40-harmonic analysis.');

orders = (1:40).';
indices = orders * cycles + 1;
assert(indices(end) < count / 2 + 1, ...
    'INV:MetricNyquist', 'The 40th harmonic must lie strictly below Nyquist.');

% 正频率的归一化 DFT 系数等于峰值相量的一半。
% 将该系数乘以 sqrt(2)，得到有效值相量。
voltage_fft = fft(vg) / count;
current_fft = fft(ig) / count;
v1 = sqrt(2) * voltage_fft(cycles + 1);
i1 = sqrt(2) * current_fft(cycles + 1);
harmonic_rms = sqrt(2) * abs(current_fft(indices));

voltage_rms = sqrt(mean(vg .^ 2));
current_rms = sqrt(mean(ig .^ 2));
fundamental_rms = abs(i1);
dc_current = mean(ig);
active_power = mean(vg .* ig);
assert(voltage_rms > 0 && current_rms > 0 && ...
    abs(v1) > 1e-12 * max(1, voltage_rms) && ...
    fundamental_rms > 1e-12 * max(1, current_rms), ...
    'INV:MetricNoFundamental', ...
    'Nonzero voltage/current RMS and fundamental components are required.');

true_pf = active_power / (voltage_rms * current_rms);
displacement_pf = real(v1 * conj(i1)) / (abs(v1) * fundamental_rms);
% 只夹紧超出余弦物理范围的浮点舍入误差。
true_pf = max(-1, min(1, true_pf));
displacement_pf = max(-1, min(1, displacement_pf));
broadband_squared = max(0, current_rms ^ 2 - dc_current ^ 2 ...
    - fundamental_rms ^ 2);

m = struct('Vrms_V', voltage_rms, 'Irms_A', current_rms, ...
    'ActivePower_W', active_power, 'TruePF', true_pf, ...
    'FundamentalCurrentRms_A', fundamental_rms, ...
    'DisplacementPF', displacement_pf, ...
    'THD40_percent', 100 * sqrt(sum(harmonic_rms(2:end) .^ 2)) / fundamental_rms, ...
    'BroadbandDistortion_percent', 100 * sqrt(broadband_squared) / fundamental_rms, ...
    'DCcurrent_A', dc_current, 'harmonic_orders', orders, ...
    'harmonic_rms_A', harmonic_rms);
end
