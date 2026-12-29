function validate_standalone_model()
%VALIDATE_STANDALONE_MODEL Check the saved model with its source folder absent.
% Runs the saved interactive 2-second case using only embedded block code and
% model-workspace constants. Restores MATLAB's original path/current folder.

root_dir = fileparts(mfilename('fullpath'));
p = init_params();
model_file = build_pll_test();
close_system('pll_test', 0);
probe_dir = fullfile(root_dir, 'results', 'standalone_check');
if ~isfolder(probe_dir)
    mkdir(probe_dir);
end
old_path = path;
old_dir = pwd;
cleaner = onCleanup(@() restore_session(old_path, old_dir));
cd(probe_dir);
rmpath(root_dir);
assert(isempty(which('sogi_pll')) && isempty(which('init_params')), ...
    'PLL:Isolation', 'The standalone check must not see project .m functions.');
load_system(model_file);
output = sim('pll_test', 'ReturnWorkspaceOutputs', 'on');
log_data = output.get('pll_log');
t = log_data.Time;
x = squeeze(log_data.Data);
if size(x, 1) ~= numel(t)
    x = x.';
end
phase_error_deg = (180/pi)*atan2(sin(x(:,2)-x(:,6)), cos(x(:,2)-x(:,6)));
frequency_error_Hz = x(:,3)-x(:,7);
voltage_error_percent = 100*abs(x(:,8)-x(:,4))./x(:,4);
events = [0, 0.5, 1.0, 1.5];
limits = [0.5, 1.0, 1.5, 2.0];
maximum_phase_deg = zeros(4, 1);
maximum_frequency_Hz = zeros(4, 1);
for n = 1:4
    settled = t >= events(n)+p.test.maximum_settling_s & t < limits(n);
    assert(any(settled), 'PLL:InteractiveWindow', 'Missing verification samples.');
    maximum_phase_deg(n) = max(abs(phase_error_deg(settled)));
    maximum_frequency_Hz(n) = max(abs(frequency_error_Hz(settled)));
    assert(all(abs(phase_error_deg(settled)) <= p.test.phase_tolerance_deg) && ...
        all(abs(frequency_error_Hz(settled)) <= p.test.frequency_tolerance_Hz) && ...
        all(voltage_error_percent(settled) <= p.test.voltage_tolerance_percent), ...
        'PLL:InteractiveTargets', 'The default interactive case failed targets.');
end
assert(all(isfinite(x(:))), 'PLL:StandaloneNonfinite', 'Nonfinite model output.');
save(fullfile(probe_dir, 'interactive_results.mat'), 't', 'x', ...
    'phase_error_deg', 'frequency_error_Hz', 'voltage_error_percent', ...
    'maximum_phase_deg', 'maximum_frequency_Hz');
fid = fopen(fullfile(probe_dir, 'standalone_status.txt'), 'w');
assert(fid >= 0, 'PLL:StandaloneStatus', 'Could not create status record.');
fprintf(fid, 'PASSED\nModel ran without init_params or sogi_pll on MATLAB path.\n');
fprintf(fid, 'Embedded default case: 50->51 Hz, +10 deg, +5 percent voltage.\n');
fclose(fid);
% Print the real native Simulink diagram for a layout check.
print('-spll_test', '-dpng', '-r120', fullfile(root_dir, 'results', 'pll_model.png'));
fprintf('STANDALONE MODEL AND DEFAULT INTERACTIVE CASE PASSED.\n');
end

function restore_session(old_path, old_dir)
cd(old_dir);
path(old_path);
end
