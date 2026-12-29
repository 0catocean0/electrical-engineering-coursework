function file = write_system_report()
%WRITE_SYSTEM_REPORT Write measured integrated results without hand copying.
root=fileparts(mfilename('fullpath'));folder=fullfile(root,'results_system');
T=readtable(fullfile(folder,'system_metrics.csv'));C=readtable(fullfile(folder,'additional_checks.csv'));
assert(height(T)==11 && all(T.Pass),'SYS:Report','Complete passing main records required.');
z=load(fullfile(folder,'nominal.mat'),'r');m=z.r.metrics;
z=load(fullfile(folder,'resolution_fine.mat'),'r');fine=z.r.metrics;
file=fullfile(root,'SYSTEM_TEST_REPORT.md');fid=fopen(file,'w','n','UTF-8');
assert(fid>=0,'SYS:ReportFile','Cannot write report.');guard=onCleanup(@() fclose(fid));
fprintf(fid,'# 两级单相并网逆变器整机联调测试报告\n\n日期：%s。环境：MATLAB R2021b 与原生 Specialized Power Systems。\n\n',datestr(now,'yyyy-mm-dd'));
fprintf(fid,'## 结论\n\n真实100V输入经Boost、公共直流电容、全桥与LCL连接理想电网。11个整机主工况全部通过，启动逻辑、轻载跳脉冲、能量对账、健康步长比较和保存SLX独立运行检查通过。没有理想400V钳位源或重复额定测试负载。\n\n');
fprintf(fid,'额定PCC输出 **%.4f W**，输入 **%.4f W**，真实PF **%.8f**，电流THD2～40 **%.4f%%**，宽带非基波残余 **%.4f%%**。母线均值 **%.4f V**、纹波 **%.4f Vpp**，其中两倍工频分量约 **%.4f Vpp**。\n\n', ...
    m.GridPowerMeter_W,m.InputPower_W,m.TruePF,m.THD40_percent,m.BroadbandDistortion_percent,m.BusMean_V,m.BusRipple_Vpp,m.BusDoubleFrequencyRipple_Vpp);
fprintf(fid,'输入至PCC效率为当前导通损耗模型估算 **%.4f%%**。模型未完整计入开关、反向恢复、磁芯、驱动、辅助电源和热损耗，不能将该值视为硬件实际效率。\n\n',m.ModelEfficiency_percent);
fprintf(fid,'## 实现与启动\n\nBoost为50kHz、1mH，母线为1000μF/ESR0.05Ω；全桥20kHz、每臂0.5μs死区，LCL为2mH/4.7μF串4.7Ω/1mH。保持数字SOGI-PLL、Boost电压PID的PI特例/电流PI和并网侧PR闭环，包含一周期更新延迟与实际采样。共用0.125μs功率步。详细增益与日志列见SYSTEM_README.md。\n\n');
fprintf(fid,'电容从已预充至输入电压开始，未模拟0V冷启动/预充限流。并网开关最初隔离；低母线限幅下桥PWM逐步预同步，PLL采上游PCC。监督器要求母线/PLL/电压失配均方估计连续40ms合格，再在实测网压过零附近并且压差合格时合闸，50μs后实际更新，合闸后30ms开始功率缓升。额定实际合闸%.5fs，闭前40ms电压差RMS %.4fV，合闸记录差压%.4fV。\n\n',m.ConnectTime_s,m.PrecloseMismatchRMS_V,m.ConnectVoltageDifference_V);
fprintf(fid,'原CCM前馈在无载启动时曾持续泵能，于0.80725s触发430V保护；整机专用控制器现于Iref<0.15A且Vbus>Vref−0.5V时跳过脉冲，原独立Boost代码保持。全部主工况是在修正后重新真实运行。\n\n');
fprintf(fid,'## 11项主测试\n\n| 工况 | 输出W | 输入W | 模型效率%% | PF | THD40%% | 宽带%% | 母线Vpp | 恢复s |\n|---|---:|---:|---:|---:|---:|---:|---:|---:|\n');
labels={'额定100V','输入90V','输入110V','100→90→110V','350→700W','700→350W','电网+5%%','50→45Hz','50→55Hz','电网相位+10°','初相90°启动'};
for k=1:height(T)
    if isnan(T.WorstRecovery_s(k)),recovery='—';else,recovery=sprintf('%.5f',T.WorstRecovery_s(k));end
    fprintf(fid,'| %s | %.3f | %.3f | %.4f | %.7f | %.4f | %.4f | %.4f | %s |\n', ...
        strrep(labels{k},'%%','%'),T.GridPowerMeter_W(k),T.InputPower_W(k),T.ModelEfficiency_percent(k), ...
        T.TruePF(k),T.THD40_percent(k),T.BroadbandDistortion_percent(k),T.BusRipple_Vpp(k),recovery);
end
fprintf(fid,'\n所有工况功率误差<2%%、真实PF>0.99、THD40和宽带残余<5%%、母线均值400±8V/纹波<8Vpp且末窗瞬时380～415V、模型效率>90%%，无锁存故障或直通。跨工况电流峰值：Boost %.4fA、i1 %.4fA、ig %.4fA；最高母线%.4fV。\n\n', ...
    max(T.PeakBoostCurrent_A),max(T.PeakInverterCurrent_A),max(T.PeakGridCurrent_A),max(T.PeakBus_V));
fprintf(fid,'恢复使用50μs控制采样的后向20ms跟踪RMSE<0.15A、功率斜坡已到目标、PLL误差<1°/0.1Hz、周期平均母线偏差<8V、并网且无故障，连续40ms后确认；最慢%.5fs，限值0.5s。0.040s是确认窗口，不表示电气误差瞬间归零。这些动态/母线容差是本阶段工程判据。\n\n',max(T.WorstRecovery_s,[],'omitnan'));
fprintf(fid,'## 能量平衡与效率口径\n\n所有界面功率及已知电阻损耗在实际功率步在线梯形积分。稳态窗恰为最后0.2s；能量采用两个完整端点，而FFT剔除重复终点，共200000点、1μs，50/45/55Hz为10/9/11周期。PF和谐波均以实际PCC电压/ig验收，没有采用逆变侧电容电流代替并网电流。\n\n');
fprintf(fid,'额定储能变化率 %.6fW；Pin−Pgrid−ΔE/T=%.6fW。其中Boost %.6fW，母线 %.6fW，全桥 %.6fW，滤波及并网开关 %.6fW。储能覆盖Boost电感、母线电容、L1/L2及LCL电容，采用扣除ESR/阻尼电阻压降后的电容本体电压。\n\n', ...
    m.StoredEnergyChange_W,m.AccountedLoss_W,m.BoostStageLoss_W,m.DCbusLoss_W,m.BridgeLoss_W,m.FilterLoss_W);
fprintf(fid,'独立核对母线能量损耗与ESR电阻积分差 %.6fW，滤波能量损耗与实际电阻积分差 %.6fW，分别低于0.03W与0.1W容差。启动电容储能增加没有当成损耗重复扣除，测得导通损耗也未再次从输入/输出效率中扣减。\n\n',C.ESRLossResidual_W,C.FilterLossResidual_W);
fprintf(fid,'## 附加验证与数值敏感性\n\n7项整机逻辑检查全部通过，包括电压失配的反相波形即使同时过零也拒绝合闸、故障锁存/复位及轻载跳脉冲恢复；另10项全桥门极死区、故障与解析指标检查也通过。原生模型在移除源码路径并切换隔离目录后仍可独立运行。\n\n');
fprintf(fid,'实际功率步由%.5fμs减半至%.5fμs，额定功率变化%.6f%%，模型效率变化%.6f个百分点，母线均值变化%.6f%%、纹波变化%.6f%%；THD由%.6f%%→%.6f%%，宽带由%.6f%%→%.6f%%。\n\n', ...
    1e6*C.BaseStep_s,1e6*C.FineStep_s,C.PowerChange_percent,C.EfficiencyChange_percentagePoints,C.BusMeanChange_percent,C.BusRippleChange_percent, ...
    m.THD40_percent,fine.THD40_percent,m.BroadbandDistortion_percent,fine.BroadbandDistortion_percent);
fprintf(fid,'步长比较通过工程容差，两个步长的健康工况均满足门限；谐波仍有时间分辨率敏感性，不宣称失真数值已高精度收敛。求解器与powergui SampleTime均显式设置，不能只覆盖工作区变量后把未变化的电气离散网络当作细步长证据。\n\n');
fprintf(fid,'## 复现与材料\n\n运行start_system.m可重建并完成11项主测试、附加检查和绘图。原始记录为results_system/<case>.mat中的r；system_metrics.csv及additional_checks.csv为表格，详细数据列见使用说明。保存SLX可直接运行。配套Word实验报告包含课程需求对照、算法、流程图、波形、调试分析、经济环境讨论及参考资料。\n\n');
fprintf(fid,'![启动](results_system/system_startup.png)\n\n![稳态](results_system/system_steady_waveforms.png)\n\n![频谱](results_system/system_fft_and_bus_spectrum.png)\n\n![动态](results_system/system_disturbances.png)\n\n![全部工况](results_system/system_case_overview.png)\n\n![功率平衡](results_system/system_power_balance.png)\n');
end
