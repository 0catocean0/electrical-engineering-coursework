function configure_waveform_scopes(model)
% 设置四个示波器，在点击“运行”时自动打开。
settings = {
    'Real_bus_voltage_scope', '直流母线电压', '电压 (V)', 'Auto', [0 450];
    'Grid_current_scope', '并网电流与参考电流', '电流 (A)', '0.10', [-6 6];
    'Inverter_output_voltage_scope', '全桥输出电压 SPWM', '电压 (V)', '0.002', [-450 450];
    'Inverter_output_current_scope', '逆变器侧电流', '电流 (A)', '0.10', [-10 10];
};
screen = get(groot, 'ScreenSize');
width = min(700, floor((screen(3)-60)/2));
height = min(460, floor((screen(4)-140)/2));
for k = 1:size(settings, 1)
    block = [model '/' settings{k,1}];
    scope = get_param(block, 'ScopeConfiguration');
    scope.OpenAtSimulationStart = true;
    scope.DisplayFullPath = false;
    scope.Title = [settings{k,2} '  （横轴：时间 / s）'];
    scope.YLabel = settings{k,3};
    scope.TimeSpan = settings{k,4};
    scope.TimeSpanOverrunAction = 'Scroll';
    scope.YLimits = settings{k,5};
    scope.Position = [screen(1)+12+mod(k-1,2)*(width+12), ...
        screen(2)+60+(1-floor((k-1)/2))*(height+14), width, height];
    if k == 2
        scope.ShowLegend = true;
    end
    set_param(block, 'Name', settings{k,2});
end
end
