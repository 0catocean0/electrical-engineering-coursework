function model_file = build_pll_test()
%BUILD_PLL_TEST Build a self-contained R2021b-compatible signal-level model.
% The two MATLAB Function blocks embed the delivered .m source. All default
% parameters are saved in the model workspace; no base-workspace setup is
% needed when opening and simulating the resulting pll_test.slx directly.

root_dir = fileparts(mfilename('fullpath'));
model_name = 'pll_test';
model_file = fullfile(root_dir, [model_name '.slx']);
p = init_params();
if bdIsLoaded(model_name)
    loaded_file = get_param(model_name, 'FileName');
    if ~isempty(loaded_file) && ~strcmpi(loaded_file, model_file)
        error('PLL:NameInUse', 'Another project already has a loaded pll_test model.');
    end
    if strcmp(get_param(model_name, 'Dirty'), 'on')
        error('PLL:UnsavedModel', ...
            'Save or close the unsaved pll_test model before rebuilding.');
    end
    close_system(model_name, 0);
end
load_system('simulink');
if isfile(model_file)
    % Rebuild the known generated model without shadowing its own .slx file.
    load_system(model_file);
    Simulink.BlockDiagram.deleteContents(model_name);
else
    new_system(model_name);
end
set_param(model_name, 'SolverType', 'Fixed-step', ...
    'Solver', 'FixedStepDiscrete', 'FixedStep', 'Ts_pll', ...
    'StartTime', '0', 'StopTime', num2str(p.interactive_stop_s), ...
    'ReturnWorkspaceOutputs', 'on', 'SaveTime', 'off', ...
    'SaveOutput', 'off', 'SignalLogging', 'off');
mw = get_param(model_name, 'ModelWorkspace');
mw.DataSource = 'Model File';
assignin(mw, 'Ts_pll', p.timing.pll_sample_s);
assignin(mw, 'pll_cfg', p.pll_cfg);
assignin(mw, 'grid_cfg', p.grid_cfg);

add_block('simulink/Sources/Digital Clock', [model_name '/Sample_clock'], ...
    'SampleTime', 'Ts_pll', 'Position', [35 180 100 210]);
add_block('simulink/Sources/Constant', [model_name '/Grid_profile'], ...
    'Value', 'grid_cfg', 'Position', [35 270 115 305]);
add_function(model_name, 'Grid_signal', 'grid_signal.m', [210 145 365 280]);
add_block('simulink/Signal Routing/Demux', [model_name '/Grid_channels'], ...
    'Outputs', '5', 'Position', [440 125 445 355]);
add_block('simulink/Sources/Constant', [model_name '/PLL_parameters'], ...
    'Value', 'pll_cfg', 'Position', [530 385 645 425]);
add_function(model_name, 'SOGI_PLL', 'sogi_pll.m', [650 145 820 280]);
add_block('simulink/Signal Routing/Demux', [model_name '/PLL_channels'], ...
    'Outputs', '7', 'Position', [890 100 895 390]);

add_block('simulink/User-Defined Functions/MATLAB Function', ...
    [model_name '/Phase_error_deg'], 'Position', [1010 280 1160 340]);
chart = find(sfroot, '-isa', 'Stateflow.EMChart', ...
    'Path', [model_name '/Phase_error_deg']);
chart.Script = sprintf(['function y = phase_error(theta_grid,theta_hat)\n' ...
    '%%#codegen\n' ...
    'delta=theta_grid-theta_hat;\n' ...
    'y=(180/pi)*atan2(sin(delta),cos(delta));\nend\n']);
chart.ChartUpdate = 'DISCRETE';
chart.SampleTime = 'Ts_pll';

add_block('simulink/User-Defined Functions/MATLAB Function', ...
    [model_name '/Reconstructed_voltage'], 'Position', [1010 35 1160 95]);
chart = find(sfroot, '-isa', 'Stateflow.EMChart', ...
    'Path', [model_name '/Reconstructed_voltage']);
chart.Script = sprintf(['function y = voltage(theta,vrms)\n' ...
    '%%#codegen\ny=sqrt(2)*vrms*sin(theta);\nend\n']);
chart.ChartUpdate = 'DISCRETE';
chart.SampleTime = 'Ts_pll';

add_block('simulink/Signal Routing/Mux', [model_name '/Voltage_pair'], ...
    'Inputs', '2', 'ShowName', 'off', 'Position', [1200 35 1205 100]);
add_block('simulink/Signal Routing/Mux', [model_name '/Frequency_pair'], ...
    'Inputs', '2', 'ShowName', 'off', 'Position', [1200 160 1205 220]);
add_block('simulink/Sinks/Scope', [model_name '/Voltage_scope'], ...
    'Position', [1255 45 1300 90]);
add_block('simulink/Sinks/Scope', [model_name '/Frequency_scope'], ...
    'Position', [1255 165 1300 210]);
add_block('simulink/Sinks/Scope', [model_name '/Phase_error_scope'], ...
    'Position', [1255 285 1300 330]);
add_block('simulink/Sinks/Scope', [model_name '/Internal_lock_scope'], ...
    'Position', [1255 390 1300 435]);
add_block('simulink/Signal Routing/Mux', [model_name '/All_logged_channels'], ...
    'Inputs', '2', 'Position', [890 535 895 600]);
add_block('simulink/Sinks/To Workspace', [model_name '/Simulation_log'], ...
    'VariableName', 'pll_log', 'SaveFormat', 'Timeseries', ...
    'MaxDataPoints', 'inf', 'Decimation', '1', ...
    'Position', [1030 545 1165 585]);

wire('Sample_clock/1', 'Grid_signal/1');
wire('Grid_profile/1', 'Grid_signal/2');
wire('Grid_signal/1', 'Grid_channels/1');
wire('Grid_channels/1', 'SOGI_PLL/1');
wire('Grid_channels/5', 'SOGI_PLL/2');
wire('PLL_parameters/1', 'SOGI_PLL/3');
wire('SOGI_PLL/1', 'PLL_channels/1');
wire('Grid_channels/2', 'Phase_error_deg/1');
wire('PLL_channels/1', 'Phase_error_deg/2');
wire('PLL_channels/1', 'Reconstructed_voltage/1');
wire('PLL_channels/3', 'Reconstructed_voltage/2');
wire('Grid_channels/1', 'Voltage_pair/1');
wire('Reconstructed_voltage/1', 'Voltage_pair/2');
wire('Voltage_pair/1', 'Voltage_scope/1');
wire('Grid_channels/3', 'Frequency_pair/1');
wire('PLL_channels/2', 'Frequency_pair/2');
wire('Frequency_pair/1', 'Frequency_scope/1');
wire('Phase_error_deg/1', 'Phase_error_scope/1');
wire('PLL_channels/7', 'Internal_lock_scope/1');
wire('Grid_signal/1', 'All_logged_channels/1');
wire('SOGI_PLL/1', 'All_logged_channels/2');
wire('All_logged_channels/1', 'Simulation_log/1');

% Unused filter-internal signals are intentionally terminated.
for port = [4, 5, 6]
    block_name = sprintf('Diagnostic_%d', port);
    add_block('simulink/Sinks/Terminator', [model_name '/' block_name], ...
        'ShowName', 'off', 'Position', [945 440+25*(port-4) 965 460+25*(port-4)]);
    wire(sprintf('PLL_channels/%d', port), [block_name '/1']);
end
add_block('simulink/Sinks/Terminator', [model_name '/True_voltage_rms'], ...
    'Position', [505 440 525 460]);
wire('Grid_channels/4', 'True_voltage_rms/1');

note = Simulink.Annotation(model_name, sprintf([ ...
    'Independent single-phase SOGI PLL | Ts = 50 us\n' ...
    'Default: 50 to 51 Hz at 0.5 s; +10 deg at 1.0 s; +5%% voltage at 1.5 s.\n' ...
    'Only sampled voltage and reset enter the estimator.\n' ...
    'Ground-truth phase/frequency are instrumentation signals only.']));
note.Position = [35 10 620 95];
note.FontSize = 11;
set_param(model_name, 'Description', sprintf([ ...
    'Stage 1: independent PLL test, generated by build_pll_test.m.\n' ...
    'Grid channels: voltage, true phase, true Hz, true Vrms, reset.\n' ...
    'PLL channels: phase, Hz, Vrms, q, alpha, beta, internal lock.\n' ...
    'Parameter defaults and complete algorithms are embedded in the model.']));
set_param(model_name, 'SimulationCommand', 'update');
save_system(model_name, model_file);
fprintf('Built %s\n', model_file);

    function wire(source, destination)
        add_line(model_name, source, destination, 'autorouting', 'on');
    end

    function add_function(mdl, block_name, file_name, position)
        block_path = [mdl '/' block_name];
        add_block('simulink/User-Defined Functions/MATLAB Function', ...
            block_path, 'Position', position);
        item = find(sfroot, '-isa', 'Stateflow.EMChart', 'Path', block_path);
        item.Script = fileread(fullfile(root_dir, file_name));
        item.ChartUpdate = 'DISCRETE';
        item.SampleTime = 'Ts_pll';
    end
end
