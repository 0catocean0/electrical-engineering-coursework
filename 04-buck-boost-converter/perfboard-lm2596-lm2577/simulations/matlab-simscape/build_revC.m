function build_revC
% Build two editable R2021b Simscape circuits and check their steady-state signals.
folder = fileparts(mfilename('fullpath'));
oldFolder = cd(folder);
restoreFolder = onCleanup(@() cd(oldFolder));
fprintf('Loading Simscape libraries...\n');
load_system('fl_lib');
load_system('nesl_utility');
load_system('simulink');

configs = struct( ...
    'model', {'Buck_16V_RevC_Simscape', 'Boost_28V_RevC_Simscape'}, ...
    'topology', {'Buck', 'Boost'}, 'title', {'降压', '升压'}, ...
    'target', {16, 28}, 'load', {8, 14}, 'frequency', {150e3, 52e3}, ...
    'duty', {71.588, 17.922}, 'capacitance', {470e-6, 940e-6}, ...
    'esr', {0.030, 0.015});
for idx = 1:numel(configs)
    build_circuit(configs(idx));
end
for idx = 1:numel(configs)
    results(idx) = check_circuit(configs(idx)); %#ok<AGROW>
end
resultTable = struct2table(results);
resultTable.Properties.VariableNames = {'通道','负载_Ω','频率_Hz','占空比_pct', ...
    '起始时间_s','结束时间_s','输出平均电压_V','输出纹波峰峰值_mV', ...
    '电感最小电流_A','电感峰值电流_A'};
writetable(resultTable, 'steady_state_simscape.csv', 'Encoding', 'UTF-8');
end

function build_circuit(cfg)
m = cfg.model;
if bdIsLoaded(m)
    close_system(m, 0);
end
fprintf('Wiring %s...\n', m);
new_system(m, 'Model');
set_param(m, 'Solver', 'ode23t', 'RelTol', '1e-6', 'AbsTol', '1e-8', ...
    'MaxStep', num2str(1/(100*cfg.frequency), 12), 'StopTime', '0.03', ...
    'ReturnWorkspaceOutputs', 'on', 'SignalLogging', 'on', 'SaveTime', 'off');
elem = 'fl_lib/Electrical/Electrical Elements/';
src = 'fl_lib/Electrical/Electrical Sources/';
sense = 'fl_lib/Electrical/Electrical Sensors/';
util = 'nesl_utility/';
buck = strcmp(cfg.topology, 'Buck');

b('V1 24 V 电源', [src 'DC Voltage Source'], [45 209 87 251], ...
    'Orientation', 'down', 'v0', '24');
b('Rs 80 mΩ', [elem 'Resistor'], [131 128 181 152], 'R', '0.08');
b('Cin 470 µF', [elem 'Capacitor'], [225 205 259 255], ...
    'Orientation', 'down', 'c', '470e-6', 'r', '0.03');
b('GND', [elem 'Electrical Reference'], [48 392 82 422], 'Orientation', 'down');
b('求解器配置', [util 'Solver' newline 'Configuration'], [125 373 185 410]);
b('PWM', 'simulink/Sources/Pulse Generator', [111 39 156 71], ...
    'PulseType', 'Time based', 'Amplitude', '1', 'Period', num2str(1/cfg.frequency, 16), ...
    'PulseWidth', num2str(cfg.duty), 'PhaseDelay', '0');
b('门极信号转换', [util 'Simulink-PS' newline 'Converter'], [220 36 265 74]);
b('Cout 输出电容', [elem 'Capacitor'], [813 204 847 250], ...
    'Orientation', 'down', 'c', num2str(cfg.capacitance, 12), 'r', num2str(cfg.esr));
b('负载电阻', [elem 'Resistor'], [916 204 950 250], ...
    'Orientation', 'down', 'R', num2str(cfg.load));
b('输出电压传感器', [sense 'Voltage Sensor'], [1005 204 1055 251], 'Orientation', 'down');
b('输出电压转换', [util 'PS-Simulink' newline 'Converter'], [1120 252 1160 286], ...
    'Unit', 'V');
b('电感电流转换', [util 'PS-Simulink' newline 'Converter'], [1120 38 1160 72], ...
    'Unit', 'A');
b('稳态示波器', 'simulink/Sinks/Scope', [1235 117 1315 182], 'NumInputPorts', '2');
scope = get_param([m '/稳态示波器'], 'ScopeConfiguration');
scope.LayoutDimensions = [2 1];
scope.TimeSpan = sprintf('%.12g', 6/cfg.frequency);
scope.TimeSpanOverrunAction = 'Scroll';
scope.YLabel = '电感电流（A）';
scope.ActiveDisplay = 2;
scope.YLabel = '输出电压（V）';
scope.ActiveDisplay = 1;

if buck
    b('Q1 开关', [elem 'Switch'], [376 116 432 164], 'Orientation', 'right', 'R_closed', '0.05', 'G_open', '1e-9');
    b('VQ 压降 1 V', [src 'DC Voltage Source'], [274 119 316 161], 'Orientation', 'right', 'v0', '1');
    b('D1 肖特基二极管', [elem 'Diode'], [457 198 491 250], ...
        'Orientation', 'up', 'Vf', '0.5', 'Ron', '0.03', 'Goff', '1e-9');
    b('L1 220 µH', [elem 'Inductor'], [537 117 597 163], 'l', '220e-6', 'r', '0.06');
    b('电感电流传感器', [sense 'Current Sensor'], [655 114 705 161]);
    net({'Rs 80 mΩ/n','Cin 470 µF/p','VQ 压降 1 V/p'});
    net({'VQ 压降 1 V/n','Q1 开关/p'});
    net({'Q1 开关/n','L1 220 µH/p','D1 肖特基二极管/n'});
    net({'L1 220 µH/n','电感电流传感器/p'});
    net({'电感电流传感器/n','Cout 输出电容/p','负载电阻/p','输出电压传感器/p'});
    groundExtra = 'D1 肖特基二极管/p';
else
    b('L1 220 µH', [elem 'Inductor'], [331 117 390 163], 'l', '220e-6', 'r', '0.06');
    b('电感电流传感器', [sense 'Current Sensor'], [446 114 496 161]);
    b('D1 肖特基二极管', [elem 'Diode'], [660 119 720 161], ...
        'Vf', '0.5', 'Ron', '0.03', 'Goff', '1e-9');
    b('Q1 开关', [elem 'Switch'], [552 190 599 247], ...
        'Orientation', 'down', 'R_closed', '0.05', 'G_open', '1e-9');
    b('VQ 压降 1 V', [src 'DC Voltage Source'], [554 270 597 313], 'Orientation', 'down', 'v0', '1');
    net({'Rs 80 mΩ/n','Cin 470 µF/p','L1 220 µH/p'});
    net({'L1 220 µH/n','电感电流传感器/p'});
    net({'电感电流传感器/n','D1 肖特基二极管/p','Q1 开关/p'});
    net({'Q1 开关/n','VQ 压降 1 V/p'});
    net({'D1 肖特基二极管/n','Cout 输出电容/p','负载电阻/p','输出电压传感器/p'});
    groundExtra = 'VQ 压降 1 V/n';
end

net({'V1 24 V 电源/p','Rs 80 mΩ/p'});
ground_bus({'V1 24 V 电源/n','输出电压传感器/n','Cin 470 µF/n', ...
    groundExtra,'Cout 输出电容/n','负载电阻/n','GND/V','求解器配置/@RConn1'});
net({'门极信号转换/@RConn1','Q1 开关/vT'});
net({'输出电压传感器/V','输出电压转换/@LConn1'});
net({'电感电流传感器/I','电感电流转换/@LConn1'});
add_line(m,'PWM/1','门极信号转换/1','autorouting','on');
lv = add_line(m,'输出电压转换/1','稳态示波器/2','autorouting','on');
li = add_line(m,'电感电流转换/1','稳态示波器/1','autorouting','on');
set_param(lv,'Name','Vout');
set_param(get_param(lv,'SrcPortHandle'),'DataLogging','on');
set_param(li,'Name','IL');
set_param(get_param(li,'SrcPortHandle'),'DataLogging','on');

note = Simulink.Annotation(m, sprintf([ ...
    '%s 24 V → %g V   Rev C 固定占空比开关模型\n' ...
    '电感 220 µH   输出电容 %g µF   负载 %g Ω   开关频率 %g kHz   占空比 %.3f%%\n' ...
    'Q1 和 VQ 用于等效芯片内部功率开关及导通压降。'], ...
    cfg.title, cfg.target, cfg.capacitance*1e6, cfg.load, cfg.frequency/1e3, cfg.duty));
note.Position = [386 438];
note.FontName = 'Microsoft YaHei';
set_param(m,'ZoomFactor','FitSystem');
save_system(m, [m '.slx']);
fprintf('Saved %s.slx\n', m);

    function b(name, lib, box, varargin)
        add_block(lib, [m '/' name], 'Position', box, varargin{:});
    end

    function net(endpoints)
        ports = cellfun(@port, endpoints);
        for j = 2:numel(ports)
            add_line(m, ports(1), ports(j), 'autorouting', 'on');
        end
    end

    function ground_bus(endpoints)
        y = 350;
        pos = @(endpoint) get_param(port(endpoint), 'Position');
        first = pos(endpoints{1});
        last = pos(endpoints{2});
        add_line(m, [first; first(1) y; last(1) y; last]);
        for j = 3:6
            p = pos(endpoints{j});
            add_line(m, [p; p(1) y]);
        end
        gnd = pos(endpoints{7});
        add_line(m, [gnd; gnd(1) y]);
        solverPort = pos(endpoints{8});
        solverTap = solverPort(1) + 25;
        add_line(m, [solverPort; solverTap solverPort(2); solverTap y]);
    end

    function handle = port(endpoint)
        parts = strsplit(endpoint, '/');
        block = [m '/' parts{1}];
        label = parts{2};
        handles = get_param(block, 'PortHandles');
        if startsWith(label, '@')
            bank = handles.(label(2:end-1));
            handle = bank(str2double(label(end)));
            return
        end
        info = jsondecode(get_param(block, 'InternalSimscapePortConfiguration'));
        sides = {'Left','Right','Top','Bottom'};
        % R2021b lists conserving port handles by the physical connection banks.
        banks = {'LConn','RConn','LConn','RConn'};
        for k = 1:numel(sides)
            group = info.(sides{k});
            if isempty(group)
                continue
            end
            n = find(strcmp({group.id}, label), 1);
            if ~isempty(n)
                bank = handles.(banks{k});
                handle = bank(n);
                return
            end
        end
        error('Unknown physical port %s', endpoint);
    end
end

function row = check_circuit(cfg)
m = cfg.model;
fprintf('Simulating %s\n', m);
out = sim(m);
v = out.logsout.getElement('Vout').Values;
i = out.logsout.getElement('IL').Values;
last = 0.03;
steady = last - 50/cfg.frequency;
row = struct('Topology', cfg.title, 'Load_ohm', cfg.load, 'Frequency_Hz', cfg.frequency, ...
    'Duty_pct', cfg.duty, 'Start_s', steady, 'End_s', last, ...
    'Vout_mean_V', time_mean(v, steady, last), ...
    'Vout_pkpk_mV', 1e3*range_in(v, steady, last), ...
    'IL_min_A', min(i.Data(i.Time >= steady)), 'IL_peak_A', max(i.Data(i.Time >= steady)));
assert(abs(row.Vout_mean_V - cfg.target) < 0.4, 'Unexpected mean output for %s', m);
assert(row.Vout_pkpk_mV > 0 && row.Vout_pkpk_mV < 300, 'Unexpected ripple for %s', m);
fprintf('%s: %.4f V mean, %.2f mV p-p, IL %.4f to %.4f A\n', ...
    m, row.Vout_mean_V, row.Vout_pkpk_mV, row.IL_min_A, row.IL_peak_A);
print(['-s' m], '-dpng', '-r150', [m '_circuit.png']);
plot_steady(v, i, cfg, last);
scope = get_param([m '/稳态示波器'], 'ScopeConfiguration');
padding = 0.15*(row.IL_peak_A-row.IL_min_A);
scope.YLimits = [row.IL_min_A-padding row.IL_peak_A+padding];
scope.ActiveDisplay = 2;
scope.YLimits = row.Vout_mean_V + 1.1*row.Vout_pkpk_mV/1000*[-1 1];
scope.ActiveDisplay = 1;
save_system(m);
close_system(m, 0);
end

function value = time_mean(signal, first, last)
[t, y] = window_data(signal, first, last);
value = trapz(t, y)/(last-first);
end

function value = range_in(signal, first, last)
[~, y] = window_data(signal, first, last);
value = max(y) - min(y);
end

function [t, y] = window_data(signal, first, last)
[st, order] = unique(signal.Time, 'last');
sy = signal.Data(order);
inside = st > first & st < last;
t = [first; st(inside); last];
y = interp1(st, sy, t, 'linear');
end

function plot_steady(v, i, cfg, last)
start = last - 6/cfg.frequency;
[tV, yV] = window_data(v,start,last);
[tI, yI] = window_data(i,start,last);
fig = figure('Visible','off','Color',[0.08 0.10 0.14],'Position',[50 50 940 570], ...
    'InvertHardcopy','off');
tile = tiledlayout(fig,2,1,'TileSpacing','compact','Padding','compact');
a = nexttile(tile);
plot(a,(tV-start)*1e6,yV,'Color',[0.34 0.79 1],'LineWidth',1.2);
ylabel(a,'输出电压（V）');
title(a,sprintf('%s稳态波形   24 V 输入   %g Ω 负载', ...
    cfg.title,cfg.load),'Color','w','FontName','Microsoft YaHei');
b = nexttile(tile);
plot(b,(tI-start)*1e6,yI,'Color',[1 0.66 0.32],'LineWidth',1.2);
ylabel(b,'电感电流（A）');
xlabel(b,'稳态窗口内的时间（µs）');
set([a b],'FontName','Microsoft YaHei','Color',[0.12 0.15 0.20],'XColor','w','YColor','w','GridColor','w', ...
    'GridAlpha',0.22,'XLim',[0 (last-start)*1e6],'XGrid','on','YGrid','on');
print(fig,'-dpng','-r170',[cfg.model '_steady.png']);
close(fig);
end