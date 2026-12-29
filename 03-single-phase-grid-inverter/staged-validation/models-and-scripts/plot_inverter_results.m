function plot_inverter_results()
%PLOT_INVERTER_RESULTS Plot only saved simulation records; never synthesize.
root=fileparts(mfilename('fullpath'));outdir=fullfile(root,'results_inverter');
z=load(fullfile(outdir,'switching_nominal.mat'),'r');r=z.r;
tf=r.fast_time;x=r.fast_data;t=r.time;slow=r.data;
set(groot,'defaultAxesFontName','Arial','defaultAxesFontSize',10);
f=figure('Visible','off','Color','w','Position',[100 100 1100 700]);
subplot(2,1,1);w=tf>=tf(end)-0.06;
yyaxis left;plot(tf(w),x(w,5),'LineWidth',1);ylabel('PCC voltage (V)');
yyaxis right;plot(tf(w),x(w,2),'LineWidth',1);hold on;
ws=t>=tf(find(w,1)) & t<=tf(end);plot(t(ws),slow(ws,16),'--','LineWidth',1);
ylabel('Grid current (A)');grid on;xlabel('Time (s)');legend('Grid voltage','Injected current','Current reference','Location','eastoutside');
title(sprintf('Native switching | %.2f W | true PF %.6f',r.metrics.ActivePower_W,r.metrics.TruePF));
subplot(2,1,2);h=r.metrics.harmonic_orders;v=100*r.metrics.harmonic_rms_A/r.metrics.FundamentalCurrentRms_A;
bar(h(2:end),v(2:end),0.75,'FaceColor',[0.10 0.45 0.65]);grid on;xlabel('Harmonic order');ylabel('Current / fundamental (%)');
title(sprintf('Integer-cycle FFT: THD(2-40) %.3f%%; broadband residual %.3f%%',r.metrics.THD40_percent,r.metrics.BroadbandDistortion_percent));
savefigs(f,'inverter_nominal_waveform_fft');
f=figure('Visible','off','Color','w','Position',[100 100 1100 740]);
% Inspect switching near the positive voltage peak, not a near-zero pulse.
pwm_start=tf(1)+0.005;
select=tf>=pwm_start & tf<pwm_start+150e-6;
tt=1e6*(tf(select)-tf(find(select,1)));q=x(select,:);
subplot(3,1,1);plot(tt,q(:,11),'Color',[0.65 0.65 0.65]);hold on;
plot(tt,q(:,14),'b',tt,-q(:,14),'r');ylabel('Carrier / modulation');legend('Triangle','m','-m');grid on;
subplot(3,1,2);stairs(tt,q(:,7),'b');hold on;stairs(tt,q(:,8)+1.3,'r');stairs(tt,q(:,9)+2.6,'Color',[0 .5 .2]);stairs(tt,q(:,10)+3.9,'Color',[.6 .2 .6]);
yticks([0.5 1.8 3.1 4.4]);yticklabels({'A upper','A lower','B upper','B lower'});grid on;ylabel('Gates (offset)');
subplot(3,1,3);stairs(tt,q(:,4),'LineWidth',1);hold on;plot(tt,q(:,6),'--','LineWidth',1);
grid on;xlabel('Time relative to window start (us)');ylabel('Bridge / DC input (V)');legend('Output vAB','DC input');
savefigs(f,'inverter_spwm');
f=figure('Visible','off','Color','w','Position',[100 100 1100 780]);
names={'power_up','grid_plus5pct','frequency_45','phase_plus10deg'};
for k=1:4
    z=load(fullfile(outdir,['switching_' names{k} '.mat']),'r');q=z.r;
    subplot(4,1,k);yyaxis left;plot(q.time,q.data(:,2),'LineWidth',0.8);hold on;plot(q.time,q.data(:,16),'--');ylabel('ig (A)');
    yyaxis right;plot(q.time,q.phase_error_deg,'Color',[0.70 0.25 0.15]);ylabel('PLL error (deg)');
    grid on;xlim([0.5 1.2]);title(strrep(names{k},'_',' '));
end
xlabel('Time (s)');savefigs(f,'inverter_dynamic');
tab=readtable(fullfile(outdir,'inverter_metrics_all.csv'));tab=tab(strcmp(tab.Model,'switching'),:);
f=figure('Visible','off','Color','w','Position',[100 100 1200 850]);
subplot(3,1,1);bar([tab.PowerTarget_W tab.ActivePower_W]);ylabel('Power (W)');legend('Command','PCC export');grid on;
subplot(3,1,2);bar(tab.TruePF);ylim([0.99 1]);ylabel('True power factor');grid on;
subplot(3,1,3);bar([tab.THD40_percent tab.BroadbandDistortion_percent]);hold on;yline(5,'r--');
ylabel('Distortion (%)');legend('THD 2-40','Broadband residual','5%');grid on;
xticks(1:height(tab));xticklabels(strrep(tab.Case,'_',' '));xtickangle(25);
savefigs(f,'inverter_case_overview');
    function savefigs(fig,name)
        exportgraphics(fig,fullfile(outdir,[name '.png']),'Resolution',180);
        exportgraphics(fig,fullfile(outdir,[name '.pdf']),'ContentType','vector');close(fig);
    end
end
