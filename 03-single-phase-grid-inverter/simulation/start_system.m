function result = start_system(case_name)
% 运行指定工况并查看波形，默认使用额定工况。
% 示例：start_system 或 start_system(grid_plus5pct)。
% 工况名称和扰动设置见 system_cases.m。
if nargin == 0
    case_name = 'nominal';
end
cases = system_cases();
index = find(strcmp({cases.name}, case_name), 1);
assert(~isempty(index), 'SYS:UnknownCase', ...
    'Select a case from: %s.', strjoin({cases.name}, ', '));

root = fileparts(mfilename('fullpath'));
model = 'grid_inverter_system';
model_file = fullfile(root, [model '.slx']);
if bdIsLoaded(model)
    assert(strcmpi(get_param(model, 'FileName'), model_file), 'SYS:ModelPath', ...
        'Close the other grid_inverter_system model before running this copy.');
else
    load_system(model_file);
end

result = run_system_case(cases(index), system_params());
open_system(model);
show_waveforms(result);
end

function show_waveforms(result)
% 末段 0.2 s 保存快速数据，用于谐波分析和 SPWM 局部放大。
t = result.time;
x = result.data;
tf = result.fast_time;
xf = result.fast_data;
metric = result.metrics;
fig = figure('Name', ['并网逆变器波形 - ' result.name], 'Color', 'w');
layout = tiledlayout(fig, 3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

ax = nexttile(layout);
plot(ax, t, x(:,6));
title(ax, '逆变器直流输入'); xlabel(ax, '时间 (s)'); ylabel(ax, '直流电压 (V)'); grid(ax, 'on');

ax = nexttile(layout);
short = tf >= tf(end) - 1e-3;
plot(ax, 1e3 * (tf(short) - tf(find(short,1))), xf(short,4));
title(ax, '全桥交流端 SPWM'); xlabel(ax, '时间 (ms)'); ylabel(ax, '桥端电压 (V)'); grid(ax, 'on');

ax = nexttile(layout);
steady = tf >= tf(end) - 0.06;
ms = 1e3 * (tf(steady) - tf(find(steady,1)));
yyaxis(ax, 'left');
plot(ax, ms, xf(steady,5)); ylabel(ax, '网侧电压 (V)');
yyaxis(ax, 'right');
plot(ax, ms, xf(steady,2)); ylabel(ax, '并网电流 (A)');
title(ax, '并网点电压与电流'); xlabel(ax, '时间 (ms)'); grid(ax, 'on');

ax = nexttile(layout);
plot(ax, t, result.phase_error_deg);
title(ax, '锁相环相位误差'); xlabel(ax, '时间 (s)'); ylabel(ax, '相位误差 (°)'); grid(ax, 'on');

ax = nexttile(layout);
cfg = result.scenario.grid_cfg;
truth = cfg(2) + (cfg(3)-cfg(2))*double(t>=cfg(4));
plot(ax, t, truth, '--', t, truth + result.frequency_error_Hz);
legend(ax, {'电网频率','估计频率'}, 'Location', 'best');
title(ax, '电网频率跟踪'); xlabel(ax, '时间 (s)'); ylabel(ax, '频率 (Hz)'); grid(ax, 'on');

ax = nexttile(layout);
relative = 100 * metric.harmonic_rms_A / metric.FundamentalCurrentRms_A;
stem(ax, 2:40, relative(2:end), 'Marker', 'none');
title(ax, '并网电流谐波'); xlabel(ax, '谐波次数'); ylabel(ax, '相对有效值 (%)'); grid(ax, 'on');
end
