function plot_system_results_classic()
%PLOT_SYSTEM_RESULTS_CLASSIC Chinese engineering-report plots from saved data.
% Only display style and visible time windows change. No signal is smoothed,
% resampled, or used to recalculate a reported performance result here.
% PNGs are 300 dpi; PDFs retain vector content. Global defaults are untouched.
root=fileparts(mfilename('fullpath'));
source=fullfile(root,'results_system');
output=fullfile(source,'classic');
if ~isfolder(output),mkdir(output);end
loaded=load(fullfile(source,'nominal.mat'),'r');
r=loaded.r;t=r.time;x=r.data;tf=r.fast_time;xf=r.fast_data;
blue=[0.20 0.37 0.49];gray=[0.50 0.49 0.46];ochre=[0.58 0.40 0.24];

% 1. Startup: keep electrical quantities and the switch state on separate axes.
fig=new_figure(17);
layout=tiledlayout(fig,4,1,'TileSpacing','compact','Padding','compact');
ax=nexttile(layout);plot(ax,t,x(:,6),'Color',blue,'LineWidth',0.85);hold(ax,'on');
plot(ax,t,x(:,30),'--','Color',gray,'LineWidth',0.8);
finish_axes(ax,'(a) 直流母线建立过程','时间 / s','母线电压 / V');
legend_plain(ax,{'母线电压','软启动参考'},'southeast');xlim(ax,[0 t(end)]);
ax=nexttile(layout);plot(ax,t,x(:,7),'Color',blue,'LineWidth',0.65);hold(ax,'on');
plot(ax,t,x(:,29),'--','Color',gray,'LineWidth',0.8);
finish_axes(ax,'(b) Boost 电感电流','时间 / s','电流 / A');
legend_plain(ax,{'电感电流','电流参考'},'southeast');xlim(ax,[0 t(end)]);
ax=nexttile(layout);plot(ax,t,x(:,11),'--','Color',gray,'LineWidth',0.8);hold(ax,'on');
plot(ax,t,x(:,26),'Color',blue,'LineWidth',0.9);
finish_axes(ax,'(c) 并网功率指令','时间 / s','功率 / W');
legend_plain(ax,{'设定功率','限斜率功率指令'},'southeast');xlim(ax,[0 t(end)]);
ylim(ax,[0 800]);
ax=nexttile(layout);stairs(ax,t,x(:,65),'Color',blue,'LineWidth',0.9);
finish_axes(ax,'(d) 并网开关状态','时间 / s','开关状态');
ylim(ax,[-0.15 1.15]);yticks(ax,[0 1]);yticklabels(ax,{'断开','闭合'});xlim(ax,[0 t(end)]);
save_figure(fig,'system_startup');

% 2. The same final 60 ms is shown in three panels, without a dual y axis.
window_start=tf(end)+r.log_step_s-0.06;
show=tf>=window_start-0.25*r.log_step_s;
tm=1000*(tf(show)-window_start);
slow=t>=window_start & t<=tf(end);
fig=new_figure(15);
layout=tiledlayout(fig,3,1,'TileSpacing','compact','Padding','compact');
ax=nexttile(layout);plot(ax,tm,xf(show,5),'Color',gray,'LineWidth',0.9);
finish_axes(ax,'(a) 电网电压','时间 / ms','电压 / V');xlim(ax,[0 60]);
ax=nexttile(layout);plot(ax,tm,xf(show,2),'Color',blue,'LineWidth',0.9);hold(ax,'on');
plot(ax,1000*(t(slow)-window_start),x(slow,21),'--','Color',gray,'LineWidth',0.8);
finish_axes(ax,'(b) 并网电流及参考','时间 / ms','电流 / A');xlim(ax,[0 60]);
legend_plain(ax,{'并网电流','电流参考'},'northeast');
ax=nexttile(layout);plot(ax,tm,xf(show,6),'Color',blue,'LineWidth',0.6);hold(ax,'on');
yline(ax,400,'--','Color',gray,'LineWidth',0.7);
finish_axes(ax,'(c) 直流母线电压','时间 / ms','电压 / V');xlim(ax,[0 60]);
% The dashed 400-V reference is identified in the report caption; omitting
% this legend keeps the last voltage peak unobscured.
save_figure(fig,'system_steady_waveforms');

% 3. Harmonic RMS ratios and the raw bus-voltage FFT use the saved fast window.
fig=new_figure(12);
layout=tiledlayout(fig,2,1,'TileSpacing','compact','Padding','compact');
ax=nexttile(layout);
relative=100*r.metrics.harmonic_rms_A/r.metrics.FundamentalCurrentRms_A;
stem(ax,2:40,relative(2:end),'Marker','none','Color',blue,'LineWidth',0.9);
finish_axes(ax,'(a) 并网电流谐波分布','谐波次数','基波电流百分比 / %');
xlim(ax,[1 41]);xticks(ax,5:5:40);
ax=nexttile(layout);
count=numel(tf);
spectrum=2*abs(fft(xf(:,6)-mean(xf(:,6))))/count;
frequency=(0:count-1)'/(count*r.log_step_s);
visible=frequency>0 & frequency<=500;
stem(ax,frequency(visible),spectrum(visible),'Marker','none','Color',blue,'LineWidth',0.8);
finish_axes(ax,'(b) 母线电压纹波频谱','频率 / Hz','电压幅值 / V');
xlim(ax,[0 500]);xticks(ax,0:100:500);
save_figure(fig,'system_fft_and_bus_spectrum');

% 4. Disturbance plots display bus voltage only, so its change is easy to read.
fig=new_figure(17);
layout=tiledlayout(fig,4,1,'TileSpacing','compact','Padding','compact');
names={'input_steps','power_down','frequency45','phase_plus10deg'};
titles={'(a) 输入电压 100 V→90 V→110 V','(b) 功率指令 700 W→350 W', ...
    '(c) 电网频率 50 Hz→45 Hz','(d) 电网相位增加 10°'};
for k=1:numel(names)
    stored=load(fullfile(source,[names{k} '.mat']),'r');record=stored.r;
    visible=record.time>=1.05;
    ax=nexttile(layout);
    plot(ax,record.time(visible),record.data(visible,6),'Color',blue,'LineWidth',0.7);
    hold(ax,'on');events=record.scenario.events_s;
    for event_index=1:numel(events)
        xline(ax,events(event_index),'--','Color',gray,'LineWidth',0.8,'HandleVisibility','off');
    end
    finish_axes(ax,titles{k},'时间 / s','母线电压 / V');
    xlim(ax,[1.05 record.time(end)]);
end
save_figure(fig,'system_disturbances');

% 5. Short Chinese case labels replace file names in the comparison plots.
data=readtable(fullfile(source,'system_metrics.csv'));
case_names={'nominal','input90','input110','input_steps','power_up','power_down', ...
    'grid_plus5pct','frequency45','frequency55','phase_plus10deg','initial_phase90deg'};
labels={'额定','90 V','110 V','输入阶跃','功率升高','功率降低', ...
    '电压升高','45 Hz','55 Hz','相位变化','90°启动'};
[present,order]=ismember(case_names,data.Case);
assert(all(present),'SYS:ClassicCases','The eleven saved main cases are required.');
data=data(order,:);positions=1:height(data);
fig=new_figure(17);
layout=tiledlayout(fig,3,1,'TileSpacing','compact','Padding','compact');
ax=nexttile(layout);bars=bar(ax,positions,[data.PowerTarget_W data.GridPowerMeter_W],0.78);
bars(1).FaceColor=[0.76 0.75 0.71];bars(2).FaceColor=blue;
set(bars,'EdgeColor','none');
finish_axes(ax,'(a) 输出功率与设定值','测试工况','功率 / W');
case_ticks(ax,labels);legend_plain(ax,{'设定值','并网输出'},'northeast');ylim(ax,[0 1000]);
ax=nexttile(layout);bars=bar(ax,positions,[data.THD40_percent data.BroadbandDistortion_percent],0.78);
bars(1).FaceColor=blue;bars(2).FaceColor=[0.72 0.71 0.67];set(bars,'EdgeColor','none');hold(ax,'on');
limit=yline(ax,5,'--','Color',ochre,'LineWidth',0.8);
finish_axes(ax,'(b) 并网电流失真','测试工况','电流失真 / %');
legend_handles=gobjects(3,1);legend_handles(1:2)=bars;legend_handles(3)=limit;
case_ticks(ax,labels);legend_plain(ax,legend_handles,{'2～40 次谐波','宽带残余','5% 限值'},'northeast');
ylim(ax,[0 7]);
ax=nexttile(layout);plot(ax,positions,data.ModelEfficiency_percent,'o','Color',blue, ...
    'MarkerFaceColor',blue,'MarkerSize',4,'LineStyle','none');hold(ax,'on');
yline(ax,90,'--','Color',gray,'LineWidth',0.7);
finish_axes(ax,'(c) 导通损耗模型下的效率','测试工况','效率 / %');
case_ticks(ax,labels);ylim(ax,[89 100]);
save_figure(fig,'system_case_overview');

% 6. Stage losses and instantaneous powers are kept separate from efficiency.
fig=new_figure(13);
layout=tiledlayout(fig,2,1,'TileSpacing','compact','Padding','compact');
losses=[r.metrics.BoostStageLoss_W,r.metrics.DCbusLoss_W,r.metrics.BridgeLoss_W,r.metrics.FilterLoss_W];
ax=nexttile(layout);bar(ax,1:4,losses,0.55,'FaceColor',blue,'EdgeColor','none');
finish_axes(ax,'(a) 额定工况各部分损耗','电路部分','平均损耗 / W');
xticks(ax,1:4);xticklabels(ax,{'Boost','母线电容','全桥','LCL 及开关'});ylim(ax,[0 ceil(max(losses))+1]);
number_labels=arrayfun(@(value)sprintf('%.2f',value),losses,'UniformOutput',false);
text(ax,1:4,losses+0.12,number_labels,'HorizontalAlignment','center','FontName','SimSun','FontSize',9);
ax=nexttile(layout);plot(ax,tm,xf(show,11).*xf(show,7),'Color',gray,'LineWidth',0.6);hold(ax,'on');
plot(ax,tm,xf(show,5).*xf(show,2),'Color',blue,'LineWidth',0.8);
finish_axes(ax,'(b) 直流输入与并网瞬时功率','时间 / ms','瞬时功率 / W');
legend_plain(ax,{'直流输入','并网输出'},'northeast');xlim(ax,[0 60]);ylim(ax,[0 1950]);
save_figure(fig,'system_power_balance');

% Extra PLL response plot is available for the discussion of grid disturbances.
fig=new_figure(12.5);
layout=tiledlayout(fig,2,1,'TileSpacing','compact','Padding','compact');
stored=load(fullfile(source,'frequency45.mat'),'r');record=stored.r;visible=record.time>=1.1;
ax=nexttile(layout);plot(ax,record.time(visible),record.frequency_error_Hz(visible),'Color',blue,'LineWidth',0.85);hold(ax,'on');
xline(ax,1.2,'--','Color',gray,'LineWidth',0.7,'HandleVisibility','off');
finish_axes(ax,'(a) 50 Hz→45 Hz 时的频率估计误差','时间 / s','频率误差 / Hz');
xlim(ax,[1.1 record.time(end)]);
ylim(ax,[-6 6]);
stored=load(fullfile(source,'phase_plus10deg.mat'),'r');record=stored.r;visible=record.time>=1.1;
ax=nexttile(layout);plot(ax,record.time(visible),record.phase_error_deg(visible),'Color',blue,'LineWidth',0.85);hold(ax,'on');
xline(ax,1.2,'--','Color',gray,'LineWidth',0.7,'HandleVisibility','off');
finish_axes(ax,'(b) 电网相位增加 10° 时的相位估计误差','时间 / s','相位误差 / °');
xlim(ax,[1.1 record.time(end)]);
ylim(ax,[-12 12]);
save_figure(fig,'system_pll_dynamics');
fprintf('Classic Chinese engineering plots saved in %s\n',output);

    function handle=new_figure(height_cm)
        handle=figure('Visible','off','Color','w','Units','centimeters', ...
            'Position',[2 2 18 height_cm],'PaperPositionMode','auto','Renderer','painters');
    end
    function finish_axes(axis_handle,panel_title,x_label,y_label)
        set(axis_handle,'FontName','SimSun','FontSize',9,'LineWidth',0.6, ...
            'TickDir','out','Box','on','XColor',[0.2 0.2 0.2],'YColor',[0.2 0.2 0.2], ...
            'XGrid','on','YGrid','on','GridColor',[0.55 0.55 0.55],'GridAlpha',0.13, ...
            'TickLabelInterpreter','none','Layer','top');
        title(axis_handle,panel_title,'FontName','SimSun','FontSize',10,'FontWeight','normal','Interpreter','none');
        xlabel(axis_handle,x_label,'FontName','SimSun','FontSize',9.5,'Interpreter','none');
        ylabel(axis_handle,y_label,'FontName','SimSun','FontSize',9.5,'Interpreter','none');
    end
    function case_ticks(axis_handle,case_labels)
        xticks(axis_handle,1:numel(case_labels));xticklabels(axis_handle,case_labels);
        xtickangle(axis_handle,30);xlim(axis_handle,[0.35 numel(case_labels)+0.65]);
    end
    function legend_plain(axis_handle,varargin)
        % Accept both automatic series selection and an explicit handle list.
        if iscell(varargin{1})
            legend(axis_handle,varargin{1},'Location',varargin{2},'Box','off', ...
                'FontName','SimSun','FontSize',8.5,'Interpreter','none');
        else
            legend(axis_handle,varargin{1},varargin{2},'Location',varargin{3},'Box','off', ...
                'FontName','SimSun','FontSize',8.5,'Interpreter','none');
        end
    end
    function save_figure(handle,name)
        exportgraphics(handle,fullfile(output,[name '.png']),'Resolution',300);
        exportgraphics(handle,fullfile(output,[name '.pdf']),'ContentType','vector');
        close(handle);
    end
end
