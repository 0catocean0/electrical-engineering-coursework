function summary = run_pll_tests()
%RUN_PLL_TESTS Build and simulate the independent PLL validation suite.
% Outputs: results/pll_test_results.mat, pll_metrics.csv, PNG figures and
% a text summary. Every run starts from reset, with nonzero grid phase.

root_dir = fileparts(mfilename('fullpath'));
p = init_params();
build_pll_test();
model_name = 'pll_test';
out_dir = fullfile(root_dir, 'results');
if ~isfolder(out_dir)
    mkdir(out_dir);
end
cases = make_cases(p);
records = repmat(struct('name', '', 'time', [], 'data', [], ...
    'phase_error_deg', [], 'frequency_error_Hz', [], 'metrics', []), ...
    numel(cases), 1);
metrics = repmat(empty_metrics(), numel(cases), 1);
for n = 1:numel(cases)
    s = cases(n);
    input = Simulink.SimulationInput(model_name);
    input = input.setVariable('grid_cfg', s.grid_cfg, 'Workspace', model_name);
    input = input.setVariable('pll_cfg', p.pll_cfg, 'Workspace', model_name);
    input = input.setVariable('Ts_pll', p.timing.pll_sample_s, 'Workspace', model_name);
    input = input.setModelParameter('StopTime', num2str(p.test.stop_time_s), ...
        'ReturnWorkspaceOutputs', 'on');
    output = sim(input);
    log_data = output.get('pll_log');
    t = log_data.Time;
    x = squeeze(log_data.Data);
    if size(x, 1) ~= numel(t)
        x = x.';
    end
    assert(size(x, 2) == 12, 'PLL:LogShape', 'Expected 12 logged channels.');
    assert(all(isfinite(x(:))), 'PLL:Nonfinite', 'Simulation produced NaN or Inf.');
    assert(max(abs(diff(t)-p.timing.pll_sample_s)) < 1e-10, ...
        'PLL:SampleTime', 'Logged samples are not at the requested period.');

    phase_error = (180/pi)*atan2(sin(x(:,2)-x(:,6)), cos(x(:,2)-x(:,6)));
    frequency_error = x(:,3)-x(:,7);
    acceptable = abs(phase_error) <= p.test.phase_tolerance_deg & ...
        abs(frequency_error) <= p.test.frequency_tolerance_Hz & ...
        x(:,8) >= p.pll.minimum_voltage_peak_V/sqrt(2) & ...
        100*abs(x(:,8)-x(:,4))./x(:,4) <= p.test.voltage_tolerance_percent;
    startup_mask = t < min(s.event_time_s, p.test.stop_time_s);
    initial_lock = first_dwell(t(startup_mask), acceptable(startup_mask), ...
        p.test.lock_dwell_s, p.timing.pll_sample_s);
    if isfinite(s.event_time_s)
        after_event = t >= s.event_time_s;
        event_lock = first_dwell(t(after_event), acceptable(after_event), ...
            p.test.lock_dwell_s, p.timing.pll_sample_s);
        recovery = event_lock - s.event_time_s;
    else
        recovery = NaN;
    end
    tail = t >= t(end)-p.test.final_window_s;
    m = empty_metrics();
    m.Case = s.name;
    m.StartupLock_s = initial_lock;
    m.Recovery_s = recovery;
    m.FinalMaxPhaseError_deg = max(abs(phase_error(tail)));
    m.FinalRMSPhaseError_deg = sqrt(mean(phase_error(tail).^2));
    m.FinalMaxFrequencyError_Hz = max(abs(frequency_error(tail)));
    m.FinalMeanFrequency_Hz = mean(x(tail,7));
    m.FinalMeanVoltageRMS_V = mean(x(tail,8));
    m.FinalVoltageError_percent = 100*max(abs(x(tail,8)-x(tail,4))./x(tail,4));
    m.FinalInternalLockFraction = mean(x(tail,12));
    bounded_frequency = all(x(:,7) >= p.pll.frequency_limits_Hz(1)-1e-10 & ...
        x(:,7) <= p.pll.frequency_limits_Hz(2)+1e-10);
    recovery_pass = ~isfinite(s.event_time_s) || ...
        (isfinite(recovery) && recovery <= p.test.maximum_settling_s);
    m.Pass = isfinite(initial_lock) && initial_lock <= p.test.maximum_settling_s && ...
        recovery_pass && ...
        all(acceptable(tail)) && bounded_frequency;
    metrics(n) = m;
    records(n) = struct('name', s.name, 'time', t, 'data', x, ...
        'phase_error_deg', phase_error, 'frequency_error_Hz', frequency_error, ...
        'metrics', m);
    fprintf('%s: pass=%d, startup=%.4f s, recovery=%.4f s, phase=%.5f deg, f=%.6f Hz\n', ...
        m.Case, m.Pass, m.StartupLock_s, m.Recovery_s, ...
        m.FinalMaxPhaseError_deg, m.FinalMaxFrequencyError_Hz);
    plot_case(records(n), s, out_dir);
end
summary = struct2table(metrics);
writetable(summary, fullfile(out_dir, 'pll_metrics.csv'));
save(fullfile(out_dir, 'pll_test_results.mat'), 'p', 'cases', 'records', 'summary');
plot_overview(records, out_dir);
write_summary(summary, p, out_dir);
assert(all(summary.Pass), 'PLL:Acceptance', 'One or more PLL tuning targets failed.');
fprintf('ALL %d PLL CASES PASSED. Results: %s\n', height(summary), out_dir);
end

function cases = make_cases(p)
disabled = 1e6;
base = [220; 50; 50; disabled; p.test.initial_grid_phase_rad; 0; disabled; 220; disabled];
names = {'steady_50Hz', 'frequency_49Hz', 'frequency_51Hz', ...
    'phase_plus_10deg', 'phase_minus_10deg', 'voltage_plus_5pct', ...
    'frequency_45Hz', 'frequency_55Hz'};
cases = repmat(struct('name', '', 'grid_cfg', base, 'event_time_s', Inf), numel(names), 1);
for n = 1:numel(names)
    cases(n).name = names{n};
end
for index = [2, 3, 7, 8]
    targets = [49, 51, 45, 55];
    mapping = [2, 3, 7, 8];
    cases(index).grid_cfg(3) = targets(mapping == index);
    cases(index).grid_cfg(4) = p.test.event_time_s;
    cases(index).event_time_s = p.test.event_time_s;
end
cases(4).grid_cfg(6) = 10*pi/180;
cases(5).grid_cfg(6) = -10*pi/180;
for index = [4, 5]
    cases(index).grid_cfg(7) = p.test.event_time_s;
    cases(index).event_time_s = p.test.event_time_s;
end
cases(6).grid_cfg(8) = 231;
cases(6).grid_cfg(9) = p.test.event_time_s;
cases(6).event_time_s = p.test.event_time_s;
end

function m = empty_metrics()
m = struct('Case', '', 'StartupLock_s', NaN, 'Recovery_s', NaN, ...
    'FinalMaxPhaseError_deg', NaN, 'FinalRMSPhaseError_deg', NaN, ...
    'FinalMaxFrequencyError_Hz', NaN, 'FinalMeanFrequency_Hz', NaN, ...
    'FinalMeanVoltageRMS_V', NaN, 'FinalVoltageError_percent', NaN, ...
    'FinalInternalLockFraction', NaN, 'Pass', false);
end

function qualified_time = first_dwell(t, condition, dwell, ts)
% Return the END of the first full qualifying interval, not its first sample.
required_samples = ceil(dwell/ts)+1;
count = 0;
qualified_time = NaN;
for n = 1:numel(t)
    if condition(n)
        count = count+1;
        if count >= required_samples
            qualified_time = t(n);
            return
        end
    else
        count = 0;
    end
end
end

function plot_case(r, s, out_dir)
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1050 850]);
cleaner = onCleanup(@() close(fig));
layout = tiledlayout(fig, 4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
title(layout, strrep(r.name, '_', ' '));
t = r.time;
x = r.data;
nexttile;
window = t >= 0.42 & t <= 0.66;
if ~isfinite(s.event_time_s)
    window = t >= 0 & t <= 0.15;
end
plot(t(window), x(window,1), 'LineWidth', 1.2); hold on;
plot(t(window), sqrt(2)*x(window,8).*sin(x(window,6)), '--', 'LineWidth', 1.2);
grid on; ylabel('Voltage (V)'); legend('Grid input', 'PLL reconstruction', 'Location', 'best');
nexttile;
plot(t, x(:,3), 'k--', t, x(:,7), 'LineWidth', 1.2);
grid on; ylabel('Frequency (Hz)'); legend('True', 'Estimated', 'Location', 'best');
nexttile;
plot(t, r.phase_error_deg, 'LineWidth', 1.2); hold on;
yline(1, 'k:'); yline(-1, 'k:'); grid on; ylabel('Phase error (deg)');
nexttile;
yyaxis left; plot(t, x(:,4), 'k--', t, x(:,8), 'LineWidth', 1.1);
ylabel('Voltage RMS (V)');
yyaxis right; plot(t, x(:,12), 'LineWidth', 0.9); ylim([-0.1, 1.2]); ylabel('Internal lock');
grid on; xlabel('Time (s)');
exportgraphics(fig, fullfile(out_dir, [r.name '.png']), 'Resolution', 160);
end

function plot_overview(records, out_dir)
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1200 760]);
cleaner = onCleanup(@() close(fig));
layout = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(layout, 'SOGI PLL independent validation');
names = {records.name};
nexttile;
for n = [1, 4, 5]
    plot(records(n).time, records(n).phase_error_deg, 'LineWidth', 1.1); hold on;
end
yline(1, 'k:'); yline(-1, 'k:'); grid on; xlabel('Time (s)'); ylabel('Phase error (deg)');
legend(strrep(names([1,4,5]), '_', ' '), 'Location', 'best');
nexttile;
for n = [2, 3, 7, 8]
    plot(records(n).time, records(n).data(:,7), 'LineWidth', 1.1); hold on;
end
grid on; xlabel('Time (s)'); ylabel('Estimated frequency (Hz)');
legend(strrep(names([2,3,7,8]), '_', ' '), 'Location', 'best');
nexttile;
for n = [2, 3, 7, 8]
    plot(records(n).time, records(n).frequency_error_Hz, 'LineWidth', 1.1); hold on;
end
yline(0.1, 'k:'); yline(-0.1, 'k:'); grid on; xlabel('Time (s)'); ylabel('Frequency error (Hz)');
nexttile;
r = records(6);
plot(r.time, r.data(:,4), 'k--', r.time, r.data(:,8), 'LineWidth', 1.2);
grid on; xlabel('Time (s)'); ylabel('Voltage RMS (V)'); legend('True', 'Estimated', 'Location', 'best');
exportgraphics(fig, fullfile(out_dir, 'pll_overview.png'), 'Resolution', 170);
end

function write_summary(summary, p, out_dir)
fid = fopen(fullfile(out_dir, 'test_summary.txt'), 'w', 'n', 'UTF-8');
assert(fid >= 0, 'PLL:SummaryFile', 'Could not create test summary.');
cleaner = onCleanup(@() fclose(fid));
fprintf(fid, 'Independent SOGI PLL stage validation\nMATLAB: %s\n', version);
fprintf(fid, 'Sample period: %.9g s\n', p.timing.pll_sample_s);
fprintf(fid, 'Targets: phase <= %.2f deg, frequency <= %.3f Hz, dwell %.3f s\n', ...
    p.test.phase_tolerance_deg, p.test.frequency_tolerance_Hz, p.test.lock_dwell_s);
fprintf(fid, 'Maximum startup/recovery target: %.3f s\n', p.test.maximum_settling_s);
fprintf(fid, 'Voltage RMS estimation tolerance: %.2f percent\n', p.test.voltage_tolerance_percent);
fprintf(fid, 'Targets are engineering choices for this stage, not course hard limits.\n');
fprintf(fid, 'Phase estimates and reference signals are compared at the same sample time.\n');
fprintf(fid, 'Frequency steps preserve phase continuity. Grid initial phase = 30 deg.\n');
fprintf(fid, 'This stage does not validate inverter PF, current THD or efficiency.\n\n');
for n = 1:height(summary)
    fprintf(fid, '%s: pass %d; startup %.6f s; recovery %.6f s; final max phase %.6g deg; final max freq %.6g Hz\n', ...
        summary.Case{n}, summary.Pass(n), summary.StartupLock_s(n), summary.Recovery_s(n), ...
        summary.FinalMaxPhaseError_deg(n), summary.FinalMaxFrequencyError_Hz(n));
end
end
