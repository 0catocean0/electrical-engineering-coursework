function summary = refresh_boost_results()
%REFRESH_BOOST_RESULTS Recompute complete-cycle metrics from saved simulations.
% No model is run. Slow logs, full-run extrema, runtime, settling criteria and
% recorded Pass verdicts are retained from the actual simulation results.
% Only the saved fast window and its dependent metrics are updated. Each MAT
% file is appended with its revised r, preserving its original s and b.

root = fileparts(mfilename('fullpath'));
outdir = fullfile(root, 'results_boost');
models = {'average', 'switching'};
names = {'nominal_100V', 'input_90V', 'input_110V', 'input_steps', ...
    'load_350_to_700W', 'load_700_to_350W', 'overload_current_limit'};
summary_file = fullfile(outdir, 'boost_summary_all.mat');
assert(isfile(summary_file), 'BOOST:RefreshSummaryMissing', ...
    'The original all-model summary MAT file is required.');
assert(exist('boost_trim_cycles', 'file') == 2, 'BOOST:TrimHelperMissing', ...
    'boost_trim_cycles.m must be available before refreshing saved results.');

% Check that every source file exists before changing any result file.
files = cell(numel(models)*numel(names), 1);
index = 0;
for model_index = 1:numel(models)
    for case_index = 1:numel(names)
        index = index + 1;
        files{index} = fullfile(outdir, ...
            [models{model_index} '_' names{case_index} '.mat']);
        assert(isfile(files{index}), 'BOOST:RefreshCaseMissing', ...
            'Missing saved case: %s', files{index});
    end
end

rows = cell(size(files));
index = 0;
for model_index = 1:numel(models)
    model_type = models{model_index};
    for case_index = 1:numel(names)
        index = index + 1;
        stored = load(files{index}, 'r', 's', 'b');
        assert(all(isfield(stored, {'r','s','b'})), 'BOOST:RefreshVariables', ...
            'Saved case must contain r, s and b: %s', files{index});
        r = stored.r;
        s = stored.s;
        b = stored.b;
        assert(strcmp(r.model, model_type) && strcmp(r.name, names{case_index}) && ...
            strcmp(s.name, names{case_index}), 'BOOST:RefreshIdentity', ...
            'Case metadata does not match its saved filename.');

        if strcmp(model_type, 'switching')
            step = b.Ts_power_s;
        else
            step = b.Ts_control_s;
        end
        [t, x] = boost_trim_cycles(r.fast_time, r.fast_data, ...
            b.switching_Hz, step, s.stop_s);
        t = t(:);
        points = round(1/(b.switching_Hz*step));
        assert(points >= 1 && abs(points*b.switching_Hz*step-1)<1e-9, ...
            'BOOST:RefreshPeriod', 'PWM period must be an integer number of steps.');
        assert(size(x,1)==numel(t) && size(x,2)==9 && numel(t)>=points && ...
            all(isfinite(t)) && all(isfinite(x(:))), 'BOOST:RefreshShape', ...
            'The trimmed fast log is empty, nonfinite or has an unexpected shape.');
        ticks = round(t/step);
        assert(mod(ticks(1),points)==0 && mod(ticks(end),points)==points-1 && ...
            mod(numel(t),points)==0 && all(diff(ticks)==1), ...
            'BOOST:RefreshCycles', 'The retained window must contain complete consecutive PWM cycles.');
        assert(all(abs(t-ticks*step)<max(1e-12,step*1e-6)) && ...
            t(end)<s.stop_s-step/2, 'BOOST:RefreshTimebase', ...
            'The retained samples must lie on the requested grid before the stop endpoint.');

        m = r.metrics;
        m.FinalBusMean_V = mean(x(:,2));
        m.FinalBusRipple_Vpp = max(x(:,2))-min(x(:,2));
        m.FinalCurrentMean_A = mean(x(:,3));
        m.InputPower_W = mean(x(:,1).*x(:,3));
        m.LoadNetworkPower_W = mean(x(:,2).*x(:,4));
        assert(isfinite(m.InputPower_W) && m.InputPower_W>0, ...
            'BOOST:RefreshInputPower', 'The retained window must have positive input power.');
        if ~s.overload
            assert(isfinite(m.LoadNetworkPower_W) && m.LoadNetworkPower_W>0, ...
                'BOOST:RefreshOutputPower', 'A normal regulated case must supply positive load power.');
        end
        m.ConductionModelEfficiency_percent = 100*m.LoadNetworkPower_W/m.InputPower_W;
        m.ActualGateDuty = mean(x(:,6));
        if strcmp(model_type, 'switching')
            cycles = numel(t)/points;
            currents = reshape(x(:,3), points, cycles);
            m.MeanSwitchCycleRipple_App = mean(max(currents,[],1)-min(currents,[],1));
        end
        if s.overload
            assert(abs(m.FinalCurrentMean_A-b.current_reference_limit_A)<0.25 && ...
                m.FinalBusMean_V<400-b.test_voltage_tolerance_V && m.FinalReadyFraction==0, ...
                'BOOST:RefreshLimit','Complete-cycle overload values violate the functional targets.');
        else
            assert(abs(m.FinalBusMean_V-400)<=b.test_voltage_tolerance_V && ...
                m.FinalBusRipple_Vpp<=b.test_ripple_limit_Vpp, ...
                'BOOST:RefreshRegulation','Complete-cycle values violate regulation targets.');
        end

        % Do not manufacture a new test verdict or change the original slow
        % record: this is solely a correction of fast-window measurement.
        r.fast_time = t;
        r.fast_data = x;
        r.metrics = m;
        save(files{index}, 'r', '-append');
        rows{index} = m;
    end
end

summary = struct2table(vertcat(rows{:}));
writetable(summary, fullfile(outdir, 'boost_metrics_all.csv'));
save(summary_file, 'summary', '-append');
fprintf('Refreshed %d saved complete-cycle measurement rows; original verdicts retained.\n', ...
    height(summary));
disp(summary);
end
