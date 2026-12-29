function file = build_grid_system()
% 搭建 Boost、全桥、LCL 与理想电网的 SPS 整机模型。
root=fileparts(mfilename('fullpath'));q=system_params();b=q.boost;a=q.inverter;
mdl='grid_inverter_system';file=fullfile(root,[mdl '.slx']);
load_system('simulink');
if bdIsLoaded(mdl)
    assert(strcmpi(get_param(mdl,'FileName'),file),'SYS:Name','Model name in use.');
    assert(strcmp(get_param(mdl,'Dirty'),'off'),'SYS:Unsaved','Save modified integrated model before rebuilding.');
    close_system(mdl,0);
end
if isfile(file),load_system(file);Simulink.BlockDiagram.deleteContents(mdl);else,new_system(mdl);end
mw=get_param(mdl,'ModelWorkspace');mw.DataSource='Model File';
v=struct('Ts_power',q.Ts_power_s,'Ts_inv',a.Ts_control_s,'Ts_boost',b.Ts_control_s, ...
    'Ts_state',q.Ts_state_s,'Ts_log',q.Ts_log_s,'T_stop',q.stop_s,'capture_start_s',q.stop_s-0.2, ...
    'grid_cfg',q.grid_cfg,'profile_cfg',q.profile_cfg,'pll_cfg',a.pll_cfg, ...
    'inv_cfg',a.controller_cfg,'inv_pwm_cfg',a.pwm_cfg,'boost_cfg',b.controller_cfg, ...
    'boost_pwm_cfg',b.pwm_cfg,'boost_sensor_cfg',b.sensor_cfg, ...
    'supervisor_cfg',q.supervisor_cfg,'extrema_cfg',q.extrema_cfg, ...
    'Vin_initial',q.initial_vin_V,'B_L',b.L_H,'B_RL',b.inductor_R_ohm, ...
    'B_C',b.C_F,'B_ESR',b.capacitor_ESR_ohm,'B_Ron',b.mosfet_Ron_ohm, ...
    'B_Rdiode',b.diode_Ron_ohm,'B_Vdiode',b.diode_Vf_V, ...
    'L1',a.L1_H,'R1',a.R1_ohm,'L2',a.L2_H,'R2',a.R2_ohm, ...
    'Cf',a.C_F,'Rd',a.Rd_ohm,'Ron',a.Ron_ohm);
names=fieldnames(v);for k=1:numel(names),assignin(mw,names{k},v.(names{k}));end
delay('Fault_feedback','Ts_boost','0',[1450 770 1585 810]);
set_param(mdl,'SolverType','Fixed-step','Solver','FixedStepDiscrete','FixedStep','Ts_power', ...
    'StartTime','0','StopTime','T_stop','ReturnWorkspaceOutputs','on', ...
    'SaveTime','off','SaveOutput','off','SignalLogging','off');
add_block('simulink/Sources/Digital Clock',[mdl '/Time'],'SampleTime','Ts_power','Position',[25 100 80 125]);
con('Grid_scenario','grid_cfg',[25 180 155 215]);em('Adjustable_grid','grid_signal.m',[195 115 360 220],'Ts_power');
wire('Time/1','Adjustable_grid/1');wire('Grid_scenario/1','Adjustable_grid/2');
dm('Grid_channels',5,[400 110 405 255]);wire('Adjustable_grid/1','Grid_channels/1');
con('Input_and_power_scenario','profile_cfg',[25 290 170 325]);em('Input_and_power','system_profile.m',[195 295 360 385],'Ts_power');
wire('Time/1','Input_and_power/1');wire('Input_and_power_scenario/1','Input_and_power/2');
dm('Profile_channels',2,[400 300 405 380]);wire('Input_and_power/1','Profile_channels/1');
stage=[mdl '/Real_two_stage_power_circuit'];
add_block('simulink/Ports & Subsystems/Subsystem',stage,'Position',[535 125 795 315]);
build_system_power_stage(stage);wire('Grid_channels/1','Real_two_stage_power_circuit/1');
wire('Profile_channels/2','Real_two_stage_power_circuit/2');
dm('Plant_channels',10,[860 110 865 435]);wire('Real_two_stage_power_circuit/1','Plant_channels/1');
load_system('spspowerguiLib');add_block('spspowerguiLib/powergui',[mdl '/powergui'], ...
    'Position',[25 1090 185 1135],'SimulationMode','Discrete','SampleTime','Ts_power', ...
    'SolverType','Tustin/Backward Euler (TBE)','x0status','blocks','Interpol','off');
con('PLL_parameters','pll_cfg',[470 410 605 445]);em('SOGI_PLL','sogi_pll.m',[665 425 835 530],'Ts_inv');
wire('Plant_channels/5','SOGI_PLL/1');wire('Grid_channels/5','SOGI_PLL/2');wire('PLL_parameters/1','SOGI_PLL/3');
mx('Boost_raw_measurements',3,[1005 125 1010 225]);
join({'Profile_channels/2','Plant_channels/6','Plant_channels/7'},'Boost_raw_measurements');
con('Boost_sensor_parameters','boost_sensor_cfg',[1040 270 1210 305]);
em('Boost_PWM_period_average','boost_measurement_average.m',[1080 125 1285 245],'Ts_power');
wire('Time/1','Boost_PWM_period_average/1');wire('Boost_raw_measurements/1','Boost_PWM_period_average/2');
wire('Boost_sensor_parameters/1','Boost_PWM_period_average/3');
dm('Boost_mean_channels',3,[1330 120 1335 245]);wire('Boost_PWM_period_average/1','Boost_mean_channels/1');
con('Supervisor_parameters','supervisor_cfg',[990 405 1150 440]);
mx('Admission_measurements',3,[925 470 930 565]);
join({'Boost_mean_channels/2','Plant_channels/5','Plant_channels/10'},'Admission_measurements');
em('Startup_and_admission','system_supervisor.m',[1040 480 1245 625],'Ts_inv');
join_to({'Time/1','Admission_measurements/1','SOGI_PLL/1','Profile_channels/1','Supervisor_parameters/1','Fault_feedback/1'},'Startup_and_admission');
dm('Admission_channels',4,[1300 475 1305 630]);wire('Startup_and_admission/1','Admission_channels/1');
delay('Grid_switch_update_delay','Ts_inv','0',[1360 560 1500 600]);
wire('Admission_channels/2','Grid_switch_update_delay/1');wire('Grid_switch_update_delay/1','Real_two_stage_power_circuit/5');
con('PR_parameters','inv_cfg',[475 625 615 660]);
mx('Inverter_measurements',4,[925 650 930 775]);
% 准 PR 对比带电容电流补偿的参考与逆变侧实测电流。
join({'Plant_channels/5','Plant_channels/1','Plant_channels/3','Plant_channels/6'},'Inverter_measurements');
em('Grid_current_PR','inverter_controller.m',[665 640 845 805],'Ts_inv');
join_to({'Time/1','Inverter_measurements/1','SOGI_PLL/1','Admission_channels/1','PR_parameters/1','Admission_channels/4'},'Grid_current_PR');
dm('Inverter_channels',7,[890 825 895 1030]);wire('Grid_current_PR/1','Inverter_channels/1');
delay('Bridge_one_period_delay','Ts_inv','0',[955 855 1110 895]);wire('Inverter_channels/1','Bridge_one_period_delay/1');
con('Boost_control_parameters','boost_cfg',[1390 270 1560 305]);
em('Boost_voltage_PID_current_PI','system_boost_controller.m',[1435 125 1655 250],'Ts_boost');
join_to({'Time/1','Boost_PWM_period_average/1','Boost_control_parameters/1','Fault_feedback/1'},'Boost_voltage_PID_current_PI');
dm('Boost_channels',8,[1710 120 1715 370]);wire('Boost_voltage_PID_current_PI/1','Boost_channels/1');
delay('Boost_one_period_delay','Ts_boost','0',[1770 135 1920 175]);wire('Boost_channels/1','Boost_one_period_delay/1');
mx('Raw_protection_currents',3,[25 615 30 735]);
join({'Plant_channels/7','Plant_channels/1','Plant_channels/2'},'Raw_protection_currents');
delay('Protection_one_tick_delay','Ts_power','[0;0;0]',[75 650 225 690]);wire('Raw_protection_currents/1','Protection_one_tick_delay/1');
dm('Delayed_currents',3,[260 620 265 740]);wire('Protection_one_tick_delay/1','Delayed_currents/1');
con('Boost_PWM_parameters','boost_pwm_cfg',[25 490 180 525]);em('Boost_PWM_and_trip','boost_pwm.m',[315 475 490 605],'Ts_power');
join_to({'Time/1','Boost_one_period_delay/1','Delayed_currents/1','Plant_channels/6','Boost_PWM_parameters/1'},'Boost_PWM_and_trip');
dm('Boost_PWM_channels',3,[525 480 530 600]);wire('Boost_PWM_and_trip/1','Boost_PWM_channels/1');
wire('Boost_PWM_channels/1','Real_two_stage_power_circuit/4');
con('Bridge_PWM_parameters','inv_pwm_cfg',[25 835 180 870]);em('Bridge_SPWM_and_trip','inverter_pwm.m',[310 795 490 940],'Ts_power');
join_to({'Time/1','Bridge_one_period_delay/1','Delayed_currents/2','Delayed_currents/3','Bridge_PWM_parameters/1'},'Bridge_SPWM_and_trip');
dm('Bridge_PWM_channels','[4 1 1 1]',[530 800 535 960]);wire('Bridge_SPWM_and_trip/1','Bridge_PWM_channels/1');
wire('Bridge_PWM_channels/1','Real_two_stage_power_circuit/3');
add_block('simulink/Math Operations/Sum',[mdl '/Combined_faults'],'Inputs','+++','Position',[1365 760 1395 825]);
join_to({'Boost_PWM_channels/3','Bridge_PWM_channels/3','Admission_channels/4'},'Combined_faults');
wire('Combined_faults/1','Fault_feedback/1');
con('Energy_parameters','extrema_cfg',[1780 415 1930 450]);
em('Fast_peaks_and_energy','system_extrema.m',[1780 485 1985 625],'Ts_power');
join_to({'Time/1','Real_two_stage_power_circuit/1','Boost_PWM_channels/3','Bridge_PWM_channels/3','Admission_channels/4','Profile_channels/2','Energy_parameters/1'},'Fast_peaks_and_energy');
dm('Extrema_channels','[1 1 1 1 1 1 1 3 8]',[2045 475 2050 715]);wire('Fast_peaks_and_energy/1','Extrema_channels/1');
% 慢速记录：电气测量、工况、锁相、PR、PWM 延迟、Boost、平均值和并网流程，
% 另含峰值、储能、故障和并网开关实际状态。
mx('Full_state_vector',14,[2150 125 2155 645]);
join({'Real_two_stage_power_circuit/1','Input_and_power/1','SOGI_PLL/1','Grid_current_PR/1', ...
    'Bridge_one_period_delay/1','Boost_voltage_PID_current_PI/1','Boost_PWM_period_average/1', ...
    'Startup_and_admission/1','Fast_peaks_and_energy/1','Boost_one_period_delay/1', ...
    'Boost_PWM_channels/3','Bridge_PWM_channels/3','Bridge_PWM_channels/4','Grid_switch_update_delay/1'},'Full_state_vector');
holdblock('State_record_rate','Ts_state',[2210 220 2330 255]);wire('Full_state_vector/1','State_record_rate/1');
logger(mdl,'State_log','system_log',[2380 215 2500 255]);wire('State_record_rate/1','State_log/1');
% 快速记录：电气测量、输入电压、门极、占空比、调制度、储能和并网状态，
% 另含故障、直通标志、电能积分和分项储能。
mx('Fast_waveform_vector',14,[2140 710 2145 1080]);
join({'Real_two_stage_power_circuit/1','Profile_channels/2','Boost_PWM_channels/1', ...
    'Bridge_PWM_channels/1','Boost_one_period_delay/1','Bridge_one_period_delay/1','Extrema_channels/7', ...
    'Grid_switch_update_delay/1','Boost_PWM_channels/3','Bridge_PWM_channels/3','Bridge_PWM_channels/4','Admission_channels/4', ...
    'Extrema_channels/9','Extrema_channels/8'},'Fast_waveform_vector');
holdblock('Waveform_record_rate','Ts_log',[2200 800 2330 835]);wire('Fast_waveform_vector/1','Waveform_record_rate/1');
add_block('simulink/Logic and Bit Operations/Compare To Constant',[mdl '/Final_window'], ...
    'relop','>=','const','capture_start_s-0.5*Ts_log','Position',[1950 1120 2110 1155]);wire('Time/1','Final_window/1');
cap=[mdl '/Steady_waveforms'];add_block('simulink/Ports & Subsystems/Enabled Subsystem',cap,'Position',[2380 780 2550 875]);
Simulink.SubSystem.deleteContents(cap);
add_block('simulink/Ports & Subsystems/Enable',[cap '/Enable'],'Position',[95 15 115 35]);
add_block('simulink/Ports & Subsystems/In1',[cap '/Waveforms'],'Position',[25 75 55 95]);
logger(cap,'Raw_log','system_fast_log',[135 65 245 105]);add_line(cap,'Waveforms/1','Raw_log/1','autorouting','on');
wire('Waveform_record_rate/1','Steady_waveforms/1');wire('Final_window/1','Steady_waveforms/Enable');
add_block('simulink/Sinks/Scope',[mdl '/Real_bus_voltage_scope'],'Position',[1780 955 1840 995]);wire('Plant_channels/6','Real_bus_voltage_scope/1');
mx('Current_and_reference',2,[1590 955 1595 1020]);join({'Plant_channels/2','Inverter_channels/2'},'Current_and_reference');
add_block('simulink/Sinks/Scope',[mdl '/Grid_current_scope'],'Position',[1670 970 1730 1010]);wire('Current_and_reference/1','Grid_current_scope/1');
add_block('simulink/Sinks/Scope',[mdl '/Inverter_output_voltage_scope'],'Position',[1780 1015 1840 1055]);
wire('Plant_channels/4','Inverter_output_voltage_scope/1');
add_block('simulink/Sinks/Scope',[mdl '/Inverter_output_current_scope'],'Position',[1780 1075 1840 1115]);
wire('Plant_channels/1','Inverter_output_current_scope/1');
% 未用于控制的解复用信号仍保存在完整日志中。
blocks=find_system(mdl,'SearchDepth',1,'BlockType','Demux');index=0;
for k=1:numel(blocks)
    lh=get_param(blocks{k},'LineHandles');
    for j=1:numel(lh.Outport)
        if lh.Outport(j)<0
            index=index+1;name=sprintf('Recorded_diagnostic_%d',index);
            add_block('simulink/Sinks/Terminator',[mdl '/' name],'ShowName','off','Position',[2200 1180+20*index 2220 1195+20*index]);
            h=get_param(blocks{k},'PortHandles');ht=get_param([mdl '/' name],'PortHandles');add_line(mdl,h.Outport(j),ht.Inport(1),'autorouting','on');
        end
    end
end
note=Simulink.Annotation(mdl,['整机主回路：100 V 直流输入 → Boost 与共享母线 → 单相全桥和 LCL 滤波 → 理想电网。' newline ...
    '母线电容预充至输入电压。母线、锁相和压差满足条件后，在网压过零附近合闸。' newline ...
    '点击“运行”会自动打开四个示波器窗口。']);note.Position=[25 0 1850 75];note.FontSize=11;
current_lines=get_param([mdl '/Current_and_reference'],'LineHandles');
set_param(current_lines.Inport(1),'Name','实测并网电流');
set_param(current_lines.Inport(2),'Name','参考电流');
configure_waveform_scopes(mdl);
set_param(mdl,'SimulationCommand','update');save_system(mdl,file);fprintf('Built %s\n',file);
    function em(name,source,pos,ts)
        block=[mdl '/' name];add_block('simulink/User-Defined Functions/MATLAB Function',block,'Position',pos);
        c=find(sfroot,'-isa','Stateflow.EMChart','Path',block);
        fid=fopen(fullfile(root,source),'rb');
        assert(fid>=0,'SYS:SourceFile','无法读取控制源文件：%s',source);
        closer=onCleanup(@() fclose(fid));
        c.Script=native2unicode(fread(fid,Inf,'*uint8').','UTF-8');
        c.ChartUpdate='DISCRETE';c.SampleTime=ts;
    end
    function con(name,value,pos),add_block('simulink/Sources/Constant',[mdl '/' name],'Value',value,'Position',pos);end
    function wire(s,d),add_line(mdl,s,d,'autorouting','on');end
    function dm(name,n,pos),add_block('simulink/Signal Routing/Demux',[mdl '/' name],'Outputs',num2str(n),'Position',pos);end
    function mx(name,n,pos),add_block('simulink/Signal Routing/Mux',[mdl '/' name],'Inputs',num2str(n),'Position',pos);end
    function delay(name,ts,ic,pos),add_block('simulink/Discrete/Unit Delay',[mdl '/' name],'SampleTime',ts,'InitialCondition',ic,'Position',pos);end
    function holdblock(name,ts,pos),add_block('simulink/Discrete/Zero-Order Hold',[mdl '/' name],'SampleTime',ts,'Position',pos);end
    function join(list,dest),for port_index=1:numel(list),wire(list{port_index},sprintf('%s/%d',dest,port_index));end,end
    function join_to(list,dest),join(list,dest);end
    function logger(parent,name,var,pos),add_block('simulink/Sinks/To Workspace',[parent '/' name], ...
        'VariableName',var,'SaveFormat','Timeseries','MaxDataPoints','inf','Decimation','1','Position',pos);end
end
