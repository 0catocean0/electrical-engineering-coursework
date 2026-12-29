function m = inverter_power_metrics(t, vg, ig, f)
%INVERTER_POWER_METRICS Signed power and distortion over a steady-state window.
% t: uniformly spaced sample times (s), without a repeated period endpoint.
% vg: PCC voltage (V); ig: injected grid-side current (A), positive from the
% inverter to the grid. f: steady fundamental frequency (Hz), not nominal Hz
% when the grid has changed frequency. Ten complete grid periods are
% recommended; any positive integer number of complete periods is accepted.
%
% RMS values include DC and all sampled spectral content. TruePF is signed
% mean(vg.*ig)/(Vrms*Irms); DisplacementPF uses only the two fundamental
% phasors. Positive ActivePower_W means export under the stated convention.
% THD40 excludes DC and sums harmonics 2:40 relative to fundamental RMS.
% BroadbandDistortion excludes DC and the fundamental but retains all other
% sampled content, including interharmonics, switching residual and noise.
% It is not identical to harmonic-only THD40.
%
% The sampling-rate check provides Nyquist margin for the 40th harmonic.
% It cannot prove that unrecorded switching harmonics were anti-aliased.
% Record adequately fast, or anti-alias before decimating; this routine
% does not filter, resample, detrend, or apply an FFT window to the inputs.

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

% N*Ts is the duration represented by N samples with no repeated endpoint.
cycles_exact = count * ts * f;
cycles = round(cycles_exact);
% Allow rounding the requested window length to the nearest sample, while
% rejecting the usual extra endpoint in an otherwise exact integer window.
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

% Positive-frequency DFT coefficients are half peak phasors. Multiplying
% by sqrt(2) converts these normalized coefficients to complex RMS phasors.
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
% Limit only floating-point overshoot beyond the physical cosine bounds.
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
