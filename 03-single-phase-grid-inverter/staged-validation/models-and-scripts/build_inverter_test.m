function files = build_inverter_test(mode)
%BUILD_INVERTER_TEST Build standalone averaged and native SPS inverter SLX.
if nargin<1, mode='all'; end
root=fileparts(mfilename('fullpath'));
a=inverter_params();
modes={'average','switching'};
if ~strcmp(mode,'all')
    assert(any(strcmp(mode,modes)),'INV:Mode','Unknown model type.');
    modes={mode};
end
load_system('simulink');
files=cell(numel(modes),1);
for ii=1:numel(modes)
    sw=strcmp(modes{ii},'switching');
    control_cfg=a.controller_cfg;
    if ~sw,control_cfg(12)=0;end % Averaged bridge has no deadtime voltage loss.
    mdl=['inverter_' modes{ii} '_test'];
    target=fullfile(root,[mdl '.slx']);
    if bdIsLoaded(mdl)
        assert(strcmpi(get_param(mdl,'FileName'),target),'INV:ModelName','Model name in use.');
        assert(strcmp(get_param(mdl,'Dirty'),'off'),'INV:Unsaved','Save modified model before rebuilding.');
        close_system(mdl,0);
    end
    if isfile(target)
        load_system(target); Simulink.BlockDiagram.deleteContents(mdl);
    else
        new_system(mdl);
    end
    mw=get_param(mdl,'ModelWorkspace');mw.DataSource='Model File';
    vars=struct('Ts_ctrl',a.Ts_control_s,'Ts_power',a.Ts_power_s, ...
        'Ts_average',a.Ts_average_s,'Ts_log',a.Ts_log_s,'T_stop',a.stop_s, ...
        'capture_start_s',a.stop_s-0.2,'grid_cfg',a.grid_cfg, ...
        'profile_cfg',a.profile_cfg,'controller_cfg',control_cfg, ...
        'pll_cfg',a.pll_cfg,'pwm_cfg',a.pwm_cfg,'plant_cfg',a.plant_cfg, ...
        'L1',a.L1_H,'R1',a.R1_ohm,'L2',a.L2_H,'R2',a.R2_ohm, ...
        'Cf',a.C_F,'Rd',a.Rd_ohm,'Ron',a.Ron_ohm);
    names=fieldnames(vars);
    for j=1:numel(names),assignin(mw,names{j},vars.(names{j}));end
    if sw, solver='FixedStepDiscrete'; step='Ts_power'; else, solver='ode4';step='Ts_average'; end
    set_param(mdl,'SolverType','Fixed-step','Solver',solver,'FixedStep',step, ...
        'StartTime','0','StopTime','T_stop','ReturnWorkspaceOutputs','on', ...
        'SaveTime','off','SaveOutput','off','SignalLogging','off');
    add_block('simulink/Sources/Digital Clock',[mdl '/Time'], ...
        'SampleTime',step,'Position',[30 100 80 125]);
    constant(mdl,'Grid_scenario','grid_cfg',[25 180 145 210]);
    em(mdl,'Adjustable_grid','grid_signal.m',[195 100 350 205],step);
    wire(mdl,'Time/1','Adjustable_grid/1');wire(mdl,'Grid_scenario/1','Adjustable_grid/2');
    demux(mdl,'Grid_channels',5,[395 100 400 240]);wire(mdl,'Adjustable_grid/1','Grid_channels/1');
    constant(mdl,'Power_and_DC_scenario','profile_cfg',[25 290 170 325]);
    em(mdl,'Power_and_DC','inverter_profile.m',[195 280 350 365],step);
    wire(mdl,'Time/1','Power_and_DC/1');wire(mdl,'Power_and_DC_scenario/1','Power_and_DC/2');
    demux(mdl,'Profile_channels',2,[395 290 400 360]);wire(mdl,'Power_and_DC/1','Profile_channels/1');
    stage=[mdl '/Full_bridge_and_LCL'];
    add_block('simulink/Ports & Subsystems/Subsystem',stage,'Position',[510 115 725 275]);
    Simulink.SubSystem.deleteContents(stage);
    if sw
        switching_stage(stage);
        component(mdl,'spspowerguiLib/powergui','powergui',[25 790 180 835], ...
            'SimulationMode','Discrete','SampleTime','Ts_power', ...
            'SolverType','Tustin/Backward Euler (TBE)','x0status','blocks','Interpol','off');
    else
        average_stage(stage);
    end
    wire(mdl,'Grid_channels/1','Full_bridge_and_LCL/1');
    wire(mdl,'Profile_channels/2','Full_bridge_and_LCL/2');
    demux(mdl,'Plant_channels',5,[790 110 795 310]);wire(mdl,'Full_bridge_and_LCL/1','Plant_channels/1');
    constant(mdl,'PLL_parameters','pll_cfg',[510 350 655 385]);
    em(mdl,'SOGI_PLL','sogi_pll.m',[710 360 885 465],'Ts_ctrl');
    wire(mdl,'Plant_channels/5','SOGI_PLL/1');wire(mdl,'Grid_channels/5','SOGI_PLL/2');
    wire(mdl,'PLL_parameters/1','SOGI_PLL/3');
    mux(mdl,'Controller_measurements',4,[940 470 945 595]);
    list={'Plant_channels/5','Plant_channels/2','Plant_channels/1','Profile_channels/2'};
    for j=1:4,wire(mdl,list{j},sprintf('Controller_measurements/%d',j));end
    constant(mdl,'PR_parameters','controller_cfg',[510 560 660 595]);
    em(mdl,'Grid_current_PR','inverter_controller.m',[710 550 895 715],'Ts_ctrl');
    wire(mdl,'Time/1','Grid_current_PR/1');wire(mdl,'Controller_measurements/1','Grid_current_PR/2');
    wire(mdl,'SOGI_PLL/1','Grid_current_PR/3');wire(mdl,'Profile_channels/1','Grid_current_PR/4');
    wire(mdl,'PR_parameters/1','Grid_current_PR/5');
    demux(mdl,'Control_channels',7,[985 615 990 830]);wire(mdl,'Grid_current_PR/1','Control_channels/1');
    add_block('simulink/Discrete/Unit Delay',[mdl '/One_PWM_period_delay'], ...
        'SampleTime','Ts_ctrl','InitialCondition','0','Position',[1060 640 1180 680]);
    wire(mdl,'Control_channels/1','One_PWM_period_delay/1');
    if sw
        constant(mdl,'PWM_parameters','pwm_cfg',[30 520 180 550]);
        em(mdl,'Unipolar_SPWM_and_trip','inverter_pwm.m',[230 440 430 590],step);
        wire(mdl,'Time/1','Unipolar_SPWM_and_trip/1');
        wire(mdl,'One_PWM_period_delay/1','Unipolar_SPWM_and_trip/2');
        add_block('simulink/Discrete/Unit Delay',[mdl '/Current_trip_tick_delay'], ...
            'SampleTime','Ts_power','InitialCondition','[0;0]', ...
            'Position',[65 635 180 675]);
        mux(mdl,'Trip_currents',2,[40 695 45 760]);
        wire(mdl,'Plant_channels/1','Trip_currents/1');wire(mdl,'Plant_channels/2','Trip_currents/2');
        wire(mdl,'Trip_currents/1','Current_trip_tick_delay/1');
        demux(mdl,'Delayed_trip_currents',2,[195 640 200 700]);
        wire(mdl,'Current_trip_tick_delay/1','Delayed_trip_currents/1');
        wire(mdl,'Delayed_trip_currents/1','Unipolar_SPWM_and_trip/3');
        wire(mdl,'Delayed_trip_currents/2','Unipolar_SPWM_and_trip/4');
        wire(mdl,'PWM_parameters/1','Unipolar_SPWM_and_trip/5');
        demux(mdl,'PWM_channels','[4 1 1 1]',[465 440 470 590]);
        wire(mdl,'Unipolar_SPWM_and_trip/1','PWM_channels/1');
        wire(mdl,'PWM_channels/1','Full_bridge_and_LCL/3');
        fault='PWM_channels/3';shoot='PWM_channels/4';fastpwm='Unipolar_SPWM_and_trip/1';
    else
        wire(mdl,'One_PWM_period_delay/1','Full_bridge_and_LCL/3');
        constant(mdl,'No_switch_fault','0',[260 460 380 490]);
        constant(mdl,'No_gate_waveforms','zeros(7,1)',[260 510 400 540]);
        fault='No_switch_fault/1';shoot=fault;fastpwm='No_gate_waveforms/1';
    end
    add_block('simulink/Discrete/Unit Delay',[mdl '/Fault_to_control'], ...
        'SampleTime','Ts_ctrl','InitialCondition','0','Position',[520 660 630 700]);
    wire(mdl,fault,'Fault_to_control/1');wire(mdl,'Fault_to_control/1','Grid_current_PR/6');
    em(mdl,'Fast_extrema','inverter_extrema.m',[960 140 1120 265],step);
    list={'Time/1','Plant_channels/1','Plant_channels/2',fault,shoot};
    for j=1:5,wire(mdl,list{j},sprintf('Fast_extrema/%d',j));end
    mux(mdl,'State_vector',6,[1220 160 1225 430]);
    list={'Full_bridge_and_LCL/1','Power_and_DC/1','SOGI_PLL/1', ...
        'Grid_current_PR/1','One_PWM_period_delay/1','Fast_extrema/1'};
    for j=1:6,wire(mdl,list{j},sprintf('State_vector/%d',j));end
    add_block('simulink/Discrete/Zero-Order Hold',[mdl '/Control_rate_log'], ...
        'SampleTime','Ts_ctrl','Position',[1280 230 1370 265]);
    wire(mdl,'State_vector/1','Control_rate_log/1');
    logblock(mdl,'State_log','inverter_log',[1420 220 1530 260]);wire(mdl,'Control_rate_log/1','State_log/1');
    mux(mdl,'Fast_vector',4,[1230 490 1235 640]);
    list={'Full_bridge_and_LCL/1','Profile_channels/2',fastpwm,'One_PWM_period_delay/1'};
    for j=1:4,wire(mdl,list{j},sprintf('Fast_vector/%d',j));end
    if sw, logstep='Ts_log'; else,logstep='Ts_average';end
    add_block('simulink/Discrete/Zero-Order Hold',[mdl '/Waveform_log_rate'], ...
        'SampleTime',logstep,'Position',[1280 510 1370 545]);
    wire(mdl,'Fast_vector/1','Waveform_log_rate/1');
    add_block('simulink/Logic and Bit Operations/Compare To Constant',[mdl '/Steady_window'], ...
        'relop','>=','const',['capture_start_s-0.5*' logstep], 'Position',[1100 840 1250 875]);
    wire(mdl,'Time/1','Steady_window/1');
    cap=[mdl '/Steady_waveform_capture'];
    add_block('simulink/Ports & Subsystems/Enabled Subsystem',cap,'Position',[1430 495 1610 595]);
    Simulink.SubSystem.deleteContents(cap);
    add_block('simulink/Ports & Subsystems/Enable',[cap '/Enable'],'Position',[95 15 115 35]);
    add_block('simulink/Ports & Subsystems/In1',[cap '/Waveforms'],'Position',[25 75 55 95]);
    logblock(cap,'Fast_log','inverter_fast_log',[135 65 245 105]);wire(cap,'Waveforms/1','Fast_log/1');
    wire(mdl,'Waveform_log_rate/1','Steady_waveform_capture/1');wire(mdl,'Steady_window/1','Steady_waveform_capture/Enable');
    mux(mdl,'Current_comparison',2,[1090 725 1095 790]);
    wire(mdl,'Plant_channels/2','Current_comparison/1');wire(mdl,'Control_channels/2','Current_comparison/2');
    add_block('simulink/Sinks/Scope',[mdl '/Grid_current_scope'],'Position',[1160 730 1220 770]);
    wire(mdl,'Current_comparison/1','Grid_current_scope/1');
    unused=cell(1,10+double(sw));
    unused(1:10)={'Grid_channels/2','Grid_channels/3','Grid_channels/4', ...
        'Plant_channels/3','Plant_channels/4','Control_channels/3', ...
        'Control_channels/4','Control_channels/5','Control_channels/6','Control_channels/7'};
    if sw,unused{11}='PWM_channels/2';end
    for j=1:numel(unused)
        name=sprintf('Logged_diagnostic_%d',j);
        add_block('simulink/Sinks/Terminator',[mdl '/' name], ...
            'ShowName','off','Position',[1310 700+20*j 1330 715+20*j]);
        wire(mdl,unused{j},[name '/1']);
    end
    ann=Simulink.Annotation(mdl,sprintf(['Independent full-bridge %s | 400 V DC | 220 Vrms / 700 W\n' ...
        'LCL: 2 mH + 4.7 uF / 4.7 ohm series damping + 1 mH\n' ...
        'Measured SOGI-PLL -> quasi-PR -> 1 PWM period delay -> unipolar SPWM.\n' ...
        'Ideal DC source: this stage does not certify the Boost/inverter combination.'],modes{ii}));
    ann.Position=[30 0 1100 75];ann.FontSize=11;
    set_param(mdl,'SimulationCommand','update');save_system(mdl,target);
    files{ii}=target;fprintf('Built %s\n',target);
end

    function em(parent,name,source,pos,ts)
        block=[parent '/' name];add_block('simulink/User-Defined Functions/MATLAB Function',block,'Position',pos);
        c=find(sfroot,'-isa','Stateflow.EMChart','Path',block);c.Script=fileread(fullfile(root,source));
        if strcmp(ts,'continuous'),c.ChartUpdate='CONTINUOUS';else,c.ChartUpdate='DISCRETE';c.SampleTime=ts;end
    end
    function constant(parent,name,value,pos)
        add_block('simulink/Sources/Constant',[parent '/' name],'Value',value,'Position',pos);
    end
    function wire(parent,s,d),add_line(parent,s,d,'autorouting','on');end
    function mux(parent,name,n,pos)
        add_block('simulink/Signal Routing/Mux',[parent '/' name],'Inputs',num2str(n),'Position',pos);
    end
    function demux(parent,name,n,pos)
        add_block('simulink/Signal Routing/Demux',[parent '/' name],'Outputs',num2str(n),'Position',pos);
    end
    function logblock(parent,name,v,pos)
        add_block('simulink/Sinks/To Workspace',[parent '/' name],'VariableName',v, ...
            'SaveFormat','Timeseries','MaxDataPoints','inf','Decimation','1','Position',pos);
    end
    function h=component(parent,lib,name,pos,varargin)
        load_system(strtok(lib,'/'));b=[parent '/' name];add_block(lib,b,'Position',pos,varargin{:});h=get_param(b,'PortHandles');
    end
    function io=ports(parent)
        labels={'Grid_voltage','DC_voltage','PWM'};io=zeros(3,1);
        for q=1:3
            b=[parent '/' labels{q}];add_block('simulink/Ports & Subsystems/In1',b, ...
                'Port',num2str(q),'Position',[20 40+65*q 50 60+65*q]);
            h=get_param(b,'PortHandles');io(q)=h.Outport;
        end
        add_block('simulink/Ports & Subsystems/Out1',[parent '/Measurements'],'Position',[1050 230 1080 250]);
    end
    function switching_stage(parent)
        io=ports(parent);
        dc=component(parent,'spsControlledVoltageSourceLib/Controlled Voltage Source','DC_source', ...
            [100 175 150 275],'Orientation','up','Initialize','off','Source_Type','DC','Measurements','None');
        bridge=component(parent,'spsUniversalBridgeLib/Universal Bridge','MOSFET_full_bridge', ...
            [275 140 375 285],'Arms','2','Device','MOSFET / Diodes','Ron','Ron','Lon','0', ...
            'SnubberResistance','1e8','SnubberCapacitance','inf','Measurements','None');
        i1=component(parent,'spsCurrentMeasurementLib/Current Measurement','Inverter_current', [420 110 465 145]);
        l1=component(parent,'spsSeriesRLCBranchLib/Series RLC Branch','L1_and_copper_R', ...
            [490 100 575 145],'BranchType','RL','Resistance','R1','Inductance','L1','SetiL0','on','InitialCurrent','0');
        cap=component(parent,'spsSeriesRLCBranchLib/Series RLC Branch','Capacitor_series_damping', ...
            [610 220 655 325],'Orientation','down','BranchType','RC','Resistance','Rd', ...
            'Capacitance','Cf','Setx0','on','InitialVoltage','0');
        l2=component(parent,'spsSeriesRLCBranchLib/Series RLC Branch','L2_and_copper_R', ...
            [690 100 775 145],'BranchType','RL','Resistance','R2','Inductance','L2','SetiL0','on','InitialCurrent','0');
        ig=component(parent,'spsCurrentMeasurementLib/Current Measurement','Grid_current', [805 110 850 145]);
        grid=component(parent,'spsControlledVoltageSourceLib/Controlled Voltage Source','Ideal_grid', ...
            [910 175 960 275],'Orientation','up','Initialize','off','Source_Type','AC','Measurements','None');
        vab=component(parent,'spsVoltageMeasurementLib/Voltage Measurement','Bridge_voltage', [405 335 450 375]);
        vg=component(parent,'spsVoltageMeasurementLib/Voltage Measurement','PCC_voltage', [875 335 920 375]);
        ground=component(parent,'spsGroundLib/Ground','DC_negative_reference',[105 360 130 385]);
        gp=[ground.LConn(:);ground.RConn(:)];
        % B bridge midpoint is AC return; it MUST NOT be tied to DC negative.
        wire(parent,dc.RConn(1),bridge.RConn(1));wire(parent,dc.LConn(1),bridge.RConn(2));
        wire(parent,dc.LConn(1),gp(1));
        wire(parent,bridge.LConn(1),i1.LConn(1));wire(parent,i1.RConn(1),l1.LConn(1));
        wire(parent,l1.RConn(1),l2.LConn(1));wire(parent,l1.RConn(1),cap.LConn(1));
        wire(parent,l2.RConn(1),ig.LConn(1));wire(parent,ig.RConn(1),grid.RConn(1));
        wire(parent,bridge.LConn(2),cap.RConn(1));wire(parent,bridge.LConn(2),grid.LConn(1));
        wire(parent,bridge.LConn(1),vab.LConn(1));wire(parent,bridge.LConn(2),vab.LConn(2));
        wire(parent,grid.RConn(1),vg.LConn(1));wire(parent,grid.LConn(1),vg.LConn(2));
        wire(parent,io(1),grid.Inport(1));wire(parent,io(2),dc.Inport(1));wire(parent,io(3),bridge.Inport(1));
        add_block('simulink/Math Operations/Sum',[parent '/Capacitor_current'],'Inputs','+-','Position',[765 430 795 470]);
        hs=get_param([parent '/Capacitor_current'],'PortHandles');
        wire(parent,i1.Outport(1),hs.Inport(1));wire(parent,ig.Outport(1),hs.Inport(2));
        mux(parent,'Measurement_vector',5,[995 185 1000 380]);h=get_param([parent '/Measurement_vector'],'PortHandles');
        measured=[i1.Outport(1),ig.Outport(1),hs.Outport(1),vab.Outport(1),vg.Outport(1)];
        for q=1:5,wire(parent,measured(q),h.Inport(q));end
        wire(parent,'Measurement_vector/1','Measurements/1');
        note=Simulink.Annotation(parent,'AC return = B midpoint. Ground references DC negative only.');note.Position=[180 20 900 50];
    end
    function average_stage(parent)
        ports(parent);
        constant(parent,'LCL_parameters','plant_cfg',[90 350 210 385]);
        em(parent,'LCL_equations','inverter_average_rhs.m',[300 115 500 280],'continuous');
        add_block('simulink/Continuous/Integrator',[parent '/LCL_energy_states'], ...
            'InitialCondition','[0;0;0]','Position',[690 80 740 125]);
        demux(parent,'Equation_outputs','[3 4]',[550 130 555 260]);
        wire(parent,'LCL_equations/1','Equation_outputs/1');
        wire(parent,'Equation_outputs/1','LCL_energy_states/1');wire(parent,'LCL_energy_states/1','LCL_equations/1');
        wire(parent,'PWM/1','LCL_equations/2');wire(parent,'Grid_voltage/1','LCL_equations/3');
        wire(parent,'DC_voltage/1','LCL_equations/4');wire(parent,'LCL_parameters/1','LCL_equations/5');
        mux(parent,'Measurement_vector',2,[910 200 915 295]);
        wire(parent,'Equation_outputs/2','Measurement_vector/1');wire(parent,'Grid_voltage/1','Measurement_vector/2');
        wire(parent,'Measurement_vector/1','Measurements/1');
    end
end
