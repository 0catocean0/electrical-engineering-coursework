function plot_system_results()
%PLOT_SYSTEM_RESULTS Figures from final saved native two-stage records only.
root=fileparts(mfilename('fullpath'));folder=fullfile(root,'results_system');
z=load(fullfile(folder,'nominal.mat'),'r');r=z.r;t=r.time;x=r.data;tf=r.fast_time;xf=r.fast_data;
set(groot,'defaultAxesFontName','Arial','defaultAxesFontSize',10);
fig=figure('Visible','off','Color','w','Position',[100 100 1100 820]);
subplot(3,1,1);plot(t,x(:,6),'LineWidth',1);hold on;plot(t,x(:,30),'--');ylabel('DC bus (V)');legend('Measured bus','Ramp reference','Location','southeast');grid on;
subplot(3,1,2);plot(t,x(:,7),'LineWidth',0.8);hold on;plot(t,x(:,29),'--');ylabel('Boost current (A)');legend('Inductor current','Current reference','Location','southeast');grid on;
subplot(3,1,3);yyaxis left;plot(t,x(:,26));hold on;plot(t,x(:,11),'--');ylabel('Power command (W)');
yyaxis right;stairs(t,x(:,65));ylabel('Grid switch');ylim([-0.1 1.2]);xlabel('Time (s)');grid on;
savefigs(fig,'system_startup');
fig=figure('Visible','off','Color','w','Position',[100 100 1100 840]);
subplot(3,1,1);select=tf>=tf(end)-0.06;
yyaxis left;plot(tf(select),xf(select,5),'LineWidth',1);ylabel('PCC voltage (V)');
yyaxis right;plot(tf(select),xf(select,2),'LineWidth',1);ylabel('Injected current (A)');grid on;
title(sprintf('Whole converter | %.2f W | true PF %.7f',r.metrics.GridPowerMeter_W,r.metrics.TruePF));
subplot(3,1,2);plot(tf(select),xf(select,6),'LineWidth',0.8);ylabel('Real DC bus (V)');grid on;
title(sprintf('Mean %.3f V; ripple %.3f Vpp; 2f component %.3f Vpp',r.metrics.BusMean_V,r.metrics.BusRipple_Vpp,r.metrics.BusDoubleFrequencyRipple_Vpp));
subplot(3,1,3);plot(tf(select),xf(select,11).*xf(select,7),'LineWidth',0.8);hold on;plot(tf(select),xf(select,5).*xf(select,2),'LineWidth',0.8);
ylabel('Instantaneous power (W)');xlabel('Time (s)');legend('DC input','PCC output','Location','eastoutside');grid on;
savefigs(fig,'system_steady_waveforms');
fig=figure('Visible','off','Color','w','Position',[100 100 1100 680]);
subplot(2,1,1);v=100*r.metrics.harmonic_rms_A/r.metrics.FundamentalCurrentRms_A;
bar(2:40,v(2:end),'FaceColor',[.10 .45 .65]);ylabel('Current / fundamental (%)');xlabel('Harmonic order');grid on;
title(sprintf('THD 2-40 %.4f%%; broadband residual %.4f%%',r.metrics.THD40_percent,r.metrics.BroadbandDistortion_percent));
subplot(2,1,2);N=numel(tf);sp=2*abs(fft(xf(:,6)-mean(xf(:,6))))/N;freq=(0:N-1)'/(N*r.log_step_s);
inside=freq>0 & freq<=500;stem(freq(inside),sp(inside),'.','Color',[.70 .25 .15]);xlabel('Frequency (Hz)');ylabel('Bus ripple peak (V)');grid on;
savefigs(fig,'system_fft_and_bus_spectrum');
fig=figure('Visible','off','Color','w','Position',[100 100 1100 920]);
names={'input_steps','power_down','frequency45','phase_plus10deg'};
for k=1:4
    z=load(fullfile(folder,[names{k} '.mat']),'r');v=z.r;
    subplot(4,1,k);yyaxis left;plot(v.time,v.data(:,6),'LineWidth',.8);ylabel('Bus (V)');
    yyaxis right;plot(v.time,v.data(:,2),'LineWidth',.6);ylabel('Grid i (A)');grid on;
    xlim([1.1 v.time(end)]);title(strrep(names{k},'_',' '));
end
xlabel('Time (s)');savefigs(fig,'system_disturbances');
tabledata=readtable(fullfile(folder,'system_metrics.csv'));
fig=figure('Visible','off','Color','w','Position',[100 100 1200 880]);
subplot(3,1,1);bar([tabledata.InputPower_W tabledata.GridPowerMeter_W]);ylabel('Mean power (W)');legend('DC input','PCC export');grid on;
subplot(3,1,2);bar(tabledata.ModelEfficiency_percent);ylim([90 100]);ylabel('Model efficiency (%)');grid on;
subplot(3,1,3);bar([tabledata.THD40_percent tabledata.BroadbandDistortion_percent]);hold on;yline(5,'r--');
ylabel('Distortion (%)');legend('THD 2-40','Broadband','5%');grid on;
xticks(1:height(tabledata));xticklabels(strrep(tabledata.Case,'_',' '));xtickangle(25);
savefigs(fig,'system_case_overview');
fig=figure('Visible','off','Color','w','Position',[100 100 1000 540]);
losses=[r.metrics.BoostStageLoss_W,r.metrics.DCbusLoss_W,r.metrics.BridgeLoss_W,r.metrics.FilterLoss_W];
bar(losses,'FaceColor',[.10 .45 .65]);xticklabels({'Boost stage','DC capacitor ESR','Full bridge','LCL and grid switch'});ylabel('Accounted mean loss (W)');grid on;
title(sprintf('Model efficiency %.4f%%; storage energy change %.5f W',r.metrics.ModelEfficiency_percent,r.metrics.StoredEnergyChange_W));
savefigs(fig,'system_power_balance');
    function savefigs(handle,name)
        exportgraphics(handle,fullfile(folder,[name '.png']),'Resolution',180);
        exportgraphics(handle,fullfile(folder,[name '.pdf']),'ContentType','vector');close(handle);
    end
end
