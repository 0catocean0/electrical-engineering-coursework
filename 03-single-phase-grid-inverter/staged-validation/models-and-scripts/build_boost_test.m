function model_files = build_boost_test(mode)
%BUILD_BOOST_TEST Build averaged and/or real SPS switching Boost models.
%   BUILD_BOOST_TEST('average'), ('switching') or default ('all').
%   Both saved models contain embedded source and model-workspace defaults.
if nargin < 1
    mode = 'all';
end
root_dir = fileparts(mfilename('fullpath'));
p = init_params();
b = p.boost;
modes = {'average', 'switching'};
if ~strcmp(mode, 'all')
    assert(any(strcmp(mode, modes)), 'BOOST:Mode', 'Unknown model mode.');
    modes = {mode};
end
model_files = cell(numel(modes), 1);
load_system('simulink');
for model_index = 1:numel(modes)
    switched = strcmp(modes{model_index}, 'switching');
    mdl = ['boost_' modes{model_index} '_test'];
    target = fullfile(root_dir, [mdl '.slx']);
    if bdIsLoaded(mdl)
        assert(strcmpi(get_param(mdl, 'FileName'), target), ...
            'BOOST:NameInUse', 'Model name belongs to another project.');
        assert(strcmp(get_param(mdl, 'Dirty'), 'off'), ...
            'BOOST:Unsaved', 'Save or close the modified Boost model before rebuilding.');
        close_system(mdl, 0);
    end
    if isfile(target)
        load_system(target);
        Simulink.BlockDiagram.deleteContents(mdl);
    else
        new_system(mdl);
    end
    mw = get_param(mdl, 'ModelWorkspace');
    mw.DataSource = 'Model File';
    values = struct('Ts_ctrl', b.Ts_control_s, 'Ts_power', b.Ts_power_s, ...
        'T_stop', b.interactive_stop_s, ...
        'capture_start_s', b.interactive_stop_s-b.capture_window_s, ...
        'controller_cfg', b.controller_cfg, 'pwm_cfg', b.pwm_cfg, ...
        'sensor_cfg', b.sensor_cfg, 'plant_cfg', b.plant_cfg, ...
        'profile_cfg', b.profile_cfg, 'Vin_initial', b.initial_vin_V, ...
        'Vdc_initial', b.initial_vdc_V, 'IL_initial', b.initial_current_A, ...
        'load_initial', b.profile_cfg(6), 'duty_initial', 0, ...
        'L_boost', b.L_H, 'R_L', b.inductor_R_ohm, 'C_dc', b.C_F, ...
        'R_ESR', b.capacitor_ESR_ohm, 'R_on', b.mosfet_Ron_ohm, ...
        'R_diode', b.diode_Ron_ohm, 'V_diode', b.diode_Vf_V, ...
        'R_load_branch', b.load_branch_R_ohm, 'R_load_on', b.load_switch_Ron_ohm);
    names = fieldnames(values);
    for j = 1:numel(names)
        assignin(mw, names{j}, values.(names{j}));
    end
    if switched
        solver = 'FixedStepDiscrete';
        base_step = 'Ts_power';
    else
        solver = 'ode4';
        base_step = 'Ts_ctrl';
    end
    set_param(mdl, 'SolverType', 'Fixed-step', 'Solver', solver, ...
        'FixedStep', base_step, 'StartTime', '0', 'StopTime', 'T_stop', ...
        'ReturnWorkspaceOutputs', 'on', 'SaveTime', 'off', 'SaveOutput', 'off', ...
        'SignalLogging', 'off');
    add_block('simulink/Sources/Digital Clock', [mdl '/Clock'], ...
        'SampleTime', base_step, 'Position', [35 90 90 120]);
    constant(mdl, 'Scenario', 'profile_cfg', [35 170 140 200]);
    em(mdl, 'Source_and_load', 'boost_profile.m', [195 100 350 205], base_step);
    add_block('simulink/Signal Routing/Demux', [mdl '/Scenario_channels'], ...
        'Outputs', '2', 'Position', [395 105 400 225]);
    signal(mdl, 'Clock/1', 'Source_and_load/1');
    signal(mdl, 'Scenario/1', 'Source_and_load/2');
    signal(mdl, 'Source_and_load/1', 'Scenario_channels/1');
    stage = [mdl '/Boost_power_stage'];
    add_block('simulink/Ports & Subsystems/Subsystem', stage, ...
        'Position', [550 105 755 260]);
    Simulink.SubSystem.deleteContents(stage);
    if switched
        build_switching_stage(stage);
        component(mdl, 'spspowerguiLib/powergui', 'powergui', [35 770 195 815], ...
            'SimulationMode', 'Discrete', 'SampleTime', 'Ts_power', ...
            'SolverType', 'Tustin/Backward Euler (TBE)', 'x0status', 'blocks', 'Interpol', 'off');
    else
        build_average_stage(stage);
    end
    signal(mdl, 'Scenario_channels/1', 'Boost_power_stage/1');
    signal(mdl, 'Scenario_channels/2', 'Boost_power_stage/3');
    add_block('simulink/Signal Routing/Demux', [mdl '/Plant_channels'], ...
        'Outputs', '4', 'Position', [820 100 825 300]);
    signal(mdl, 'Boost_power_stage/1', 'Plant_channels/1');
    add_block('simulink/Signal Routing/Mux', [mdl '/Raw_measurements'], ...
        'Inputs', '3', 'ShowName', 'off', 'Position', [920 360 925 435]);
    signal(mdl, 'Scenario_channels/1', 'Raw_measurements/1');
    signal(mdl, 'Plant_channels/1', 'Raw_measurements/2');
    signal(mdl, 'Plant_channels/2', 'Raw_measurements/3');
    if switched
        constant(mdl, 'Sensor_parameters', 'sensor_cfg', [995 305 1175 340]);
        em(mdl, 'PWM_cycle_average', 'boost_measurement_average.m', ...
            [995 365 1175 480], base_step);
        signal(mdl, 'Clock/1', 'PWM_cycle_average/1');
        signal(mdl, 'Raw_measurements/1', 'PWM_cycle_average/2');
        signal(mdl, 'Sensor_parameters/1', 'PWM_cycle_average/3');
        measurement_source = 'PWM_cycle_average/1';
    else
        measurement_source = 'Raw_measurements/1';
    end
    constant(mdl, 'Control_parameters', 'controller_cfg', [445 530 590 565]);
    em(mdl, 'Voltage_PID_and_current_PI', 'boost_controller.m', ...
        [655 500 885 650], 'Ts_ctrl');
    signal(mdl, 'Clock/1', 'Voltage_PID_and_current_PI/1');
    signal(mdl, measurement_source, 'Voltage_PID_and_current_PI/2');
    signal(mdl, 'Control_parameters/1', 'Voltage_PID_and_current_PI/3');
    add_block('simulink/Signal Routing/Demux', [mdl '/Control_channels'], ...
        'Outputs', '8', 'Position', [955 515 960 750]);
    signal(mdl, 'Voltage_PID_and_current_PI/1', 'Control_channels/1');
    add_block('simulink/Discrete/Unit Delay', [mdl '/One_cycle_PWM_update_delay'], ...
        'SampleTime', 'Ts_ctrl', 'InitialCondition', 'duty_initial', ...
        'Position', [1050 540 1140 580]);
    signal(mdl, 'Control_channels/1', 'One_cycle_PWM_update_delay/1');
    if switched
        constant(mdl, 'PWM_parameters', 'pwm_cfg', [55 590 180 625]);
        em(mdl, 'PWM_and_fast_trip', 'boost_pwm.m', [265 340 455 475], base_step);
        signal(mdl, 'Clock/1', 'PWM_and_fast_trip/1');
        signal(mdl, 'One_cycle_PWM_update_delay/1', 'PWM_and_fast_trip/2');
        signal(mdl, 'Plant_channels/2', 'PWM_and_fast_trip/3');
        signal(mdl, 'Plant_channels/1', 'PWM_and_fast_trip/4');
        signal(mdl, 'PWM_parameters/1', 'PWM_and_fast_trip/5');
        add_block('simulink/Signal Routing/Demux', [mdl '/PWM_channels'], ...
            'Outputs', '3', 'Position', [495 345 500 455]);
        signal(mdl, 'PWM_and_fast_trip/1', 'PWM_channels/1');
        signal(mdl, 'PWM_channels/1', 'Boost_power_stage/2');
        fault_source = 'PWM_channels/3';
        gate_source = 'PWM_channels/1';
        carrier_source = 'PWM_channels/2';
    else
        constant(mdl, 'No_fast_switching_fault', '0', [265 360 390 390]);
        constant(mdl, 'No_carrier_in_average_model', '0', [265 425 390 455]);
        signal(mdl, 'One_cycle_PWM_update_delay/1', 'Boost_power_stage/2');
        fault_source = 'No_fast_switching_fault/1';
        gate_source = 'One_cycle_PWM_update_delay/1';
        carrier_source = 'No_carrier_in_average_model/1';
    end
    add_block('simulink/Discrete/Unit Delay', [mdl '/Fault_to_control_delay'], ...
        'SampleTime', 'Ts_ctrl', 'InitialCondition', '0', ...
        'Position', [470 685 560 720]);
    signal(mdl, fault_source, 'Fault_to_control_delay/1');
    signal(mdl, 'Fault_to_control_delay/1', 'Voltage_PID_and_current_PI/4');

    em(mdl, 'Fast_extrema', 'boost_extrema.m', [1010 170 1160 275], base_step);
    signal(mdl, 'Clock/1', 'Fast_extrema/1');
    signal(mdl, 'Plant_channels/2', 'Fast_extrema/2');
    signal(mdl, 'Plant_channels/1', 'Fast_extrema/3');
    % Slow log: packed physical/controller/averaged data, plus fast extrema.
    add_block('simulink/Signal Routing/Mux', [mdl '/Slow_log_vector'], ...
        'Inputs', '9', 'Position', [1250 130 1255 470]);
    slow_sources = {'Scenario_channels/1','Boost_power_stage/1', ...
        'One_cycle_PWM_update_delay/1','Voltage_PID_and_current_PI/1', ...
        'Scenario_channels/2',fault_source,measurement_source,gate_source,'Fast_extrema/1'};
    % Length 23: vin,plant(4),duty,control(8),load,fault,meas(3),gate,extrema(3).
    for j = 1:numel(slow_sources)
        signal(mdl, slow_sources{j}, sprintf('Slow_log_vector/%d', j));
    end
    add_block('simulink/Discrete/Zero-Order Hold', [mdl '/Control_rate_log'], ...
        'SampleTime', 'Ts_ctrl', 'Position', [1315 210 1400 245]);
    signal(mdl, 'Slow_log_vector/1', 'Control_rate_log/1');
    add_block('simulink/Sinks/To Workspace', [mdl '/State_log'], ...
        'VariableName', 'boost_log', 'SaveFormat', 'Timeseries', ...
        'MaxDataPoints', 'inf', 'Decimation', '1', 'Position', [1450 205 1560 250]);
    signal(mdl, 'Control_rate_log/1', 'State_log/1');
    add_block('simulink/Sinks/Scope', [mdl '/Bus_voltage_scope'], ...
        'Position', [1310 555 1360 595]);
    add_block('simulink/Signal Routing/Mux', [mdl '/Voltage_reference_pair'], ...
        'Inputs', '2', 'ShowName', 'off', 'Position', [1185 560 1190 620]);
    signal(mdl, 'Plant_channels/1', 'Voltage_reference_pair/1');
    signal(mdl, 'Control_channels/3', 'Voltage_reference_pair/2');
    signal(mdl, 'Voltage_reference_pair/1', 'Bus_voltage_scope/1');
    add_block('simulink/Sinks/Scope', [mdl '/Inductor_current_scope'], ...
        'Position', [1310 675 1360 715]);
    signal(mdl, 'Plant_channels/2', 'Inductor_current_scope/1');
    % Complete fast record only in the final 2 ms, avoiding multi-GB logs.
    add_block('simulink/Signal Routing/Mux', [mdl '/Fast_log_vector'], ...
        'Inputs', '6', 'Position', [1450 470 1455 655]);
    fast_sources = {'Scenario_channels/1','Boost_power_stage/1',gate_source, ...
        carrier_source,'One_cycle_PWM_update_delay/1',fault_source};
    for j = 1:numel(fast_sources)
        signal(mdl, fast_sources{j}, sprintf('Fast_log_vector/%d', j));
    end
    add_block('simulink/Logic and Bit Operations/Compare To Constant', ...
        [mdl '/Final_capture_window'], 'relop', '>=', 'const', 'capture_start_s-0.5*Ts_power', ...
        'Position', [1120 820 1260 855]);
    signal(mdl, 'Clock/1', 'Final_capture_window/1');
    capture = [mdl '/Switching_waveform_capture'];
    add_block('simulink/Ports & Subsystems/Enabled Subsystem', capture, ...
        'Position', [1515 515 1695 625]);
    Simulink.SubSystem.deleteContents(capture);
    add_block('simulink/Ports & Subsystems/Enable', [capture '/Enable'], 'Position', [110 20 130 40]);
    add_block('simulink/Ports & Subsystems/In1', [capture '/Waveforms'], 'Position', [30 80 60 100]);
    add_block('simulink/Sinks/To Workspace', [capture '/Fast_log'], ...
        'VariableName', 'boost_switch_log', 'SaveFormat', 'Timeseries', ...
        'MaxDataPoints', 'inf', 'Decimation', '1', 'Position', [135 70 245 110]);
    signal(capture, 'Waveforms/1', 'Fast_log/1');
    signal(mdl, 'Fast_log_vector/1', 'Switching_waveform_capture/1');
    signal(mdl, 'Final_capture_window/1', 'Switching_waveform_capture/Enable');
    % Controller diagnostics are included in the vector log.
    for j = [4,5,6,7,8]
        add_block('simulink/Sinks/Terminator', [mdl sprintf('/Control_diag_%d',j)], ...
            'ShowName', 'off', 'Position', [1015 720+25*(j-4) 1035 740+25*(j-4)]);
        signal(mdl, sprintf('Control_channels/%d',j), sprintf('Control_diag_%d/1',j));
    end
    add_block('simulink/Sinks/Terminator', [mdl '/Unused_load_current_display'], ...
        'ShowName', 'off', 'Position', [865 270 885 290]);
    signal(mdl, 'Plant_channels/3', 'Unused_load_current_display/1');
    add_block('simulink/Sinks/Terminator', [mdl '/Unused_switch_voltage_display'], ...
        'ShowName', 'off', 'Position', [865 310 885 330]);
    signal(mdl, 'Plant_channels/4', 'Unused_switch_voltage_display/1');
    add_block('simulink/Sinks/Terminator', [mdl '/Unused_current_reference_display'], ...
        'ShowName', 'off', 'Position', [1015 655 1035 675]);
    signal(mdl, 'Control_channels/2', 'Unused_current_reference_display/1');
    annotation = Simulink.Annotation(mdl, sprintf([ ...
        'Boost independent %s model | 100 V to 400 V | 700 W rated resistor load\n' ...
        'Initial capacitor precharged to Vin; this is not a zero-volt cold start.\n' ...
        'Voltage PI special case of PID -> current PI -> one-cycle update delay.'], modes{model_index}));
    annotation.Position = [35 5 1000 65];
    annotation.FontSize = 11;
    set_param(mdl, 'SimulationCommand', 'update');
    save_system(mdl, target);
    model_files{model_index} = target;
    fprintf('Built %s\n', target);
end

    function em(parent, name, source, position, sample_time)
        block = [parent '/' name];
        add_block('simulink/User-Defined Functions/MATLAB Function', block, 'Position', position);
        chart = find(sfroot, '-isa', 'Stateflow.EMChart', 'Path', block);
        chart.Script = fileread(fullfile(root_dir, source));
        chart.ChartUpdate = 'DISCRETE';
        chart.SampleTime = sample_time;
    end

    function constant(parent, name, value, position)
        add_block('simulink/Sources/Constant', [parent '/' name], 'Value', value, 'Position', position);
    end

    function signal(parent, source, destination)
        add_line(parent, source, destination, 'autorouting', 'on');
    end

    function physical(parent, source, destination)
        add_line(parent, source, destination, 'autorouting', 'on');
    end

    function handles = component(parent, library, name, position, varargin)
        load_system(strtok(library, '/'));
        block = [parent '/' name];
        add_block(library, block, 'Position', position, varargin{:});
        handles = get_param(block, 'PortHandles');
    end

    function build_switching_stage(parent)
        add_block('simulink/Ports & Subsystems/In1', [parent '/Vin_command'], 'Port', '1', 'Position', [20 55 50 75]);
        add_block('simulink/Ports & Subsystems/In1', [parent '/Gate'], 'Port', '2', 'Position', [245 300 275 320]);
        add_block('simulink/Ports & Subsystems/In1', [parent '/Load_command'], 'Port', '3', 'Position', [915 120 945 140]);
        src = component(parent, 'spsControlledVoltageSourceLib/Controlled Voltage Source', ...
            'Input_source', [70 155 120 255], 'Orientation', 'up', ...
            'Initialize', 'off', 'Source_Type', 'DC', 'Measurements', 'None');
        cin = component(parent, 'spsCurrentMeasurementLib/Current Measurement', ...
            'Inductor_current_sensor', [165 140 215 175]);
        ind = component(parent, 'spsSeriesRLCBranchLib/Series RLC Branch', ...
            'Boost_inductor', [265 130 345 175], 'BranchType', 'RL', ...
            'Resistance', 'R_L', 'Inductance', 'L_boost', 'SetiL0', 'on', 'InitialCurrent', 'IL_initial');
        mos = component(parent, 'spsMosfetLib/Mosfet', 'Power_MOSFET', ...
            [375 235 425 320], 'Orientation', 'down', 'Ron', 'R_on', ...
            'Lon', '0', 'Rd', '0.01', 'Vfd', '0.8', 'IC', '0', ...
            'Rs', '1e8', 'Cs', 'inf', 'Measurements', 'off');
        dio = component(parent, 'spsDiodeLib/Diode', 'Boost_diode', ...
            [455 135 515 180], 'Ron', 'R_diode', 'Lon', '0', 'Vf', 'V_diode', ...
            'Rs', '1e8', 'Cs', 'inf', 'Measurements', 'off');
        cap = component(parent, 'spsSeriesRLCBranchLib/Series RLC Branch', ...
            'DC_capacitor_and_ESR', [620 230 670 330], 'Orientation', 'down', ...
            'BranchType', 'RC', 'Resistance', 'R_ESR', 'Capacitance', 'C_dc', ...
            'Setx0', 'on', 'InitialVoltage', 'Vdc_initial');
        cout = component(parent, 'spsCurrentMeasurementLib/Current Measurement', ...
            'Load_current_sensor', [735 140 785 175]);
        rbase = component(parent, 'spsSeriesRLCBranchLib/Series RLC Branch', ...
            'Base_350W_resistor', [825 245 875 340], 'Orientation', 'down', ...
            'BranchType', 'R', 'Resistance', 'R_load_branch');
        sw = component(parent, 'spsIdealSwitchLib/Ideal Switch', 'Load_switch', ...
            [1010 200 1055 275], 'Orientation', 'down', 'Ron', 'R_load_on', ...
            'IC', 'load_initial', 'Rs', '1e8', 'Cs', 'inf', 'Measurements', 'off');
        rextra = component(parent, 'spsSeriesRLCBranchLib/Series RLC Branch', ...
            'Additional_350W_resistor', [1010 315 1060 405], 'Orientation', 'down', ...
            'BranchType', 'R', 'Resistance', 'R_load_branch');
        vbus = component(parent, 'spsVoltageMeasurementLib/Voltage Measurement', ...
            'DC_bus_voltage_sensor', [565 385 605 425]);
        vsw = component(parent, 'spsVoltageMeasurementLib/Voltage Measurement', ...
            'Switch_node_voltage_sensor', [360 385 400 425]);
        g = component(parent, 'spsGroundLib/Ground', 'Electrical_ground', [75 420 100 445]);
        gp = [g.LConn(:); g.RConn(:)];
        physical(parent, src.RConn(1), cin.LConn(1));
        physical(parent, cin.RConn(1), ind.LConn(1));
        physical(parent, ind.RConn(1), dio.LConn(1));
        physical(parent, ind.RConn(1), mos.LConn(1));
        physical(parent, ind.RConn(1), vsw.LConn(1));
        physical(parent, dio.RConn(1), cap.LConn(1));
        physical(parent, dio.RConn(1), cout.LConn(1));
        physical(parent, dio.RConn(1), vbus.LConn(1));
        physical(parent, cout.RConn(1), rbase.LConn(1));
        physical(parent, cout.RConn(1), sw.LConn(1));
        physical(parent, sw.RConn(1), rextra.LConn(1));
        negatives = [src.LConn(1), mos.RConn(1), cap.RConn(1), rbase.RConn(1), ...
            rextra.RConn(1), vbus.LConn(2), vsw.LConn(2)];
        for nn = 1:numel(negatives)
            physical(parent, gp(1), negatives(nn));
        end
        add_line(parent, get_param([parent '/Vin_command'],'PortHandles').Outport(1), src.Inport(1), 'autorouting', 'on');
        add_line(parent, get_param([parent '/Gate'],'PortHandles').Outport(1), mos.Inport(1), 'autorouting', 'on');
        add_line(parent, get_param([parent '/Load_command'],'PortHandles').Outport(1), sw.Inport(1), 'autorouting', 'on');
        add_block('simulink/Signal Routing/Mux', [parent '/Measurements'], ...
            'Inputs', '4', 'Position', [1130 200 1135 335]);
        measured_ports = [vbus.Outport(1), cin.Outport(1), cout.Outport(1), vsw.Outport(1)];
        mh = get_param([parent '/Measurements'], 'PortHandles');
        for nn = 1:4
            add_line(parent, measured_ports(nn), mh.Inport(nn), 'autorouting', 'on');
        end
        add_block('simulink/Ports & Subsystems/Out1', [parent '/Measured_states'], 'Position', [1190 250 1220 270]);
        signal(parent, 'Measurements/1', 'Measured_states/1');
    end

    function build_average_stage(parent)
        add_block('simulink/Ports & Subsystems/In1', [parent '/Vin'], 'Port', '1', 'Position', [30 45 60 65]);
        add_block('simulink/Ports & Subsystems/In1', [parent '/Duty'], 'Port', '2', 'Position', [30 100 60 120]);
        add_block('simulink/Ports & Subsystems/In1', [parent '/Load'], 'Port', '3', 'Position', [30 155 60 175]);
        constant(parent, 'Plant_parameters', 'plant_cfg', [35 235 150 270]);
        block = [parent '/CCM_average_equations'];
        add_block('simulink/User-Defined Functions/MATLAB Function', block, 'Position', [280 70 490 225]);
        chart = find(sfroot, '-isa', 'Stateflow.EMChart', 'Path', block);
        chart.Script = fileread(fullfile(root_dir, 'boost_average_rhs.m'));
        chart.ChartUpdate = 'CONTINUOUS';
        add_block('simulink/Signal Routing/Demux', [parent '/Equation_outputs'], ...
            'Outputs', '4', 'Position', [545 75 550 255]);
        signal(parent, 'CCM_average_equations/1', 'Equation_outputs/1');
        add_block('simulink/Signal Routing/Mux', [parent '/Derivatives'], ...
            'Inputs', '2', 'Position', [600 90 605 150]);
        signal(parent, 'Equation_outputs/1', 'Derivatives/1');
        signal(parent, 'Equation_outputs/2', 'Derivatives/2');
        add_block('simulink/Continuous/Integrator', [parent '/Energy_states'], ...
            'InitialCondition', '[IL_initial; Vdc_initial]', ...
            'LimitOutput', 'on', 'UpperSaturationLimit', '[inf; inf]', ...
            'LowerSaturationLimit', '[0; 0]', 'Position', [680 95 730 145]);
        signal(parent, 'Derivatives/1', 'Energy_states/1');
        signal(parent, 'Energy_states/1', 'CCM_average_equations/1');
        signal(parent, 'Duty/1', 'CCM_average_equations/2');
        signal(parent, 'Vin/1', 'CCM_average_equations/3');
        signal(parent, 'Load/1', 'CCM_average_equations/4');
        signal(parent, 'Plant_parameters/1', 'CCM_average_equations/5');
        add_block('simulink/Signal Routing/Demux', [parent '/State_channels'], ...
            'Outputs', '2', 'Position', [785 85 790 180]);
        signal(parent, 'Energy_states/1', 'State_channels/1');
        add_block('simulink/Signal Routing/Mux', [parent '/Measured_states_vector'], ...
            'Inputs', '4', 'Position', [850 235 855 365]);
        signal(parent, 'Equation_outputs/3', 'Measured_states_vector/1');
        signal(parent, 'State_channels/1', 'Measured_states_vector/2');
        signal(parent, 'Equation_outputs/4', 'Measured_states_vector/3');
        constant(parent, 'No_switch_node_waveform', '0', [665 320 790 355]);
        signal(parent, 'No_switch_node_waveform/1', 'Measured_states_vector/4');
        add_block('simulink/Ports & Subsystems/Out1', [parent '/Measured_states'], 'Position', [925 285 955 305]);
        signal(parent, 'Measured_states_vector/1', 'Measured_states/1');
        add_block('simulink/Sinks/Terminator', [parent '/Capacitor_internal_voltage'], ...
            'ShowName', 'off', 'Position', [820 165 840 185]);
        signal(parent, 'State_channels/2', 'Capacitor_internal_voltage/1');
    end
end
