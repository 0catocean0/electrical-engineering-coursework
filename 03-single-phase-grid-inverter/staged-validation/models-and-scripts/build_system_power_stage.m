function build_system_power_stage(parent)
%BUILD_SYSTEM_POWER_STAGE One SPS energy network: Vin -> Boost -> bridge/LCL.
% There is no ideal 400-V source, dependent DC bus source or rated load bank.
Simulink.SubSystem.deleteContents(parent);
labels={'Grid_voltage','Input_voltage','Bridge_gates','Boost_gate','Grid_connect'};
io=zeros(5,1);
for k=1:5
    add_block('simulink/Ports & Subsystems/In1',[parent '/' labels{k}], ...
        'Port',num2str(k),'Position',[20 50+60*k 50 70+60*k]);
    h=get_param([parent '/' labels{k}],'PortHandles');io(k)=h.Outport;
end
src=c('spsControlledVoltageSourceLib/Controlled Voltage Source','DC100V_input',[90 170 140 270], ...
    'Orientation','up','Initialize','off','Source_Type','DC','Measurements','None');
il=c('spsCurrentMeasurementLib/Current Measurement','Boost_input_current',[180 100 225 135]);
lb=c('spsSeriesRLCBranchLib/Series RLC Branch','Boost_L_and_R',[265 90 345 135], ...
    'BranchType','RL','Resistance','B_RL','Inductance','B_L','SetiL0','on','InitialCurrent','0');
mos=c('spsMosfetLib/Mosfet','Boost_MOSFET',[360 225 410 310], ...
    'Orientation','down','Ron','B_Ron','Lon','0','Rd','0.01','Vfd','0.8','IC','0', ...
    'Rs','1e8','Cs','inf','Measurements','off');
dio=c('spsDiodeLib/Diode','Boost_diode',[420 95 480 140], ...
    'Ron','B_Rdiode','Lon','0','Vf','B_Vdiode','Rs','1e8','Cs','inf','Measurements','off');
id=c('spsCurrentMeasurementLib/Current Measurement','Diode_current',[515 100 560 135]);
cap=c('spsSeriesRLCBranchLib/Series RLC Branch','Real_DC_capacitor_ESR',[600 225 650 325], ...
    'Orientation','down','BranchType','RC','Resistance','B_ESR','Capacitance','B_C', ...
    'Setx0','on','InitialVoltage','Vin_initial');
ibus=c('spsCurrentMeasurementLib/Current Measurement','Bridge_DC_current',[700 100 745 135]);
bridge=c('spsUniversalBridgeLib/Universal Bridge','MOSFET_full_bridge',[795 155 895 300], ...
    'Arms','2','Device','MOSFET / Diodes','Ron','Ron','Lon','0', ...
    'SnubberResistance','1e8','SnubberCapacitance','inf','Measurements','None');
i1=c('spsCurrentMeasurementLib/Current Measurement','Inverter_current',[950 100 995 135]);
l1=c('spsSeriesRLCBranchLib/Series RLC Branch','L1_and_R',[1025 90 1105 135], ...
    'BranchType','RL','Resistance','R1','Inductance','L1','SetiL0','on','InitialCurrent','0');
cf=c('spsSeriesRLCBranchLib/Series RLC Branch','LCL_C_and_damping',[1145 225 1195 325], ...
    'Orientation','down','BranchType','RC','Resistance','Rd','Capacitance','Cf','Setx0','on','InitialVoltage','0');
l2=c('spsSeriesRLCBranchLib/Series RLC Branch','L2_and_R',[1235 90 1315 135], ...
    'BranchType','RL','Resistance','R2','Inductance','L2','SetiL0','on','InitialCurrent','0');
ig=c('spsCurrentMeasurementLib/Current Measurement','Grid_current',[1350 100 1395 135]);
sw=c('spsIdealSwitchLib/Ideal Switch','Grid_isolation_switch',[1435 95 1485 145], ...
    'Ron','0.001','IC','0','Rs','1e6','Cs','inf','Measurements','off');
grid=c('spsControlledVoltageSourceLib/Controlled Voltage Source','Ideal_AC_grid',[1545 185 1595 285], ...
    'Orientation','up','Initialize','off','Source_Type','AC','Measurements','None');
vb=c('spsVoltageMeasurementLib/Voltage Measurement','DC_bus_voltage',[570 400 615 440]);
vab=c('spsVoltageMeasurementLib/Voltage Measurement','Bridge_voltage',[920 400 965 440]);
vg=c('spsVoltageMeasurementLib/Voltage Measurement','PCC_voltage',[1510 400 1555 440]);
vn=c('spsVoltageMeasurementLib/Voltage Measurement','LCL_node_voltage',[1150 400 1195 440]);
g=c('spsGroundLib/Ground','DC_negative_reference',[100 400 125 425]);gp=[g.LConn(:);g.RConn(:)];
w(src.RConn(1),il.LConn(1));w(il.RConn(1),lb.LConn(1));w(lb.RConn(1),dio.LConn(1));
w(lb.RConn(1),mos.LConn(1));w(dio.RConn(1),id.LConn(1));w(id.RConn(1),cap.LConn(1));
w(id.RConn(1),ibus.LConn(1));w(ibus.RConn(1),bridge.RConn(1));w(id.RConn(1),vb.LConn(1));
neg=[src.LConn(1),mos.RConn(1),cap.RConn(1),bridge.RConn(2),vb.LConn(2)];
for k=1:numel(neg),w(gp(1),neg(k));end
% AC return is B midpoint, never the DC negative reference.
w(bridge.LConn(1),i1.LConn(1));w(i1.RConn(1),l1.LConn(1));w(l1.RConn(1),l2.LConn(1));
w(l1.RConn(1),cf.LConn(1));w(l2.RConn(1),ig.LConn(1));w(ig.RConn(1),sw.LConn(1));
w(sw.RConn(1),grid.RConn(1));w(bridge.LConn(2),grid.LConn(1));w(bridge.LConn(2),cf.RConn(1));
w(bridge.LConn(1),vab.LConn(1));w(bridge.LConn(2),vab.LConn(2));
w(grid.RConn(1),vg.LConn(1));w(grid.LConn(1),vg.LConn(2));
w(l1.RConn(1),vn.LConn(1));w(bridge.LConn(2),vn.LConn(2));
w(io(1),grid.Inport(1));w(io(2),src.Inport(1));w(io(3),bridge.Inport(1));
w(io(4),mos.Inport(1));w(io(5),sw.Inport(1));
add_block('simulink/Math Operations/Sum',[parent '/Capacitor_current'],'Inputs','+-','Position',[1290 510 1320 550]);
hc=get_param([parent '/Capacitor_current'],'PortHandles');w(i1.Outport(1),hc.Inport(1));w(ig.Outport(1),hc.Inport(2));
add_block('simulink/Signal Routing/Mux',[parent '/All_measurements'],'Inputs','10','Position',[1710 190 1715 555]);
hm=get_param([parent '/All_measurements'],'PortHandles');
measured=[i1.Outport(1),ig.Outport(1),hc.Outport(1),vab.Outport(1),vg.Outport(1), ...
    vb.Outport(1),il.Outport(1),ibus.Outport(1),id.Outport(1),vn.Outport(1)];
for k=1:10,w(measured(k),hm.Inport(k));end
add_block('simulink/Ports & Subsystems/Out1',[parent '/Measurements'],'Position',[1770 340 1800 360]);
add_line(parent,'All_measurements/1','Measurements/1','autorouting','on');
note=Simulink.Annotation(parent,['100-V source -> Boost L/MOSFET/diode -> real DC capacitor -> full bridge -> LCL -> grid switch -> AC grid.' newline ...
    'No ideal high-voltage source and no rated resistive test load. AC return is B midpoint.']);
note.Position=[95 0 1700 60];note.FontSize=11;
    function h=c(lib,name,pos,varargin)
        load_system(strtok(lib,'/'));block=[parent '/' name];add_block(lib,block,'Position',pos,varargin{:});h=get_param(block,'PortHandles');
    end
    function w(from,to),add_line(parent,from,to,'autorouting','on');end
end
