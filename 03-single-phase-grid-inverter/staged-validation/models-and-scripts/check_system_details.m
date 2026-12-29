function checks = check_system_details()
%CHECK_SYSTEM_DETAILS Healthy resolution comparison and physical audit gates.
root=fileparts(mfilename('fullpath'));folder=fullfile(root,'results_system');
q=system_params();cases=system_cases();
logic=check_system_logic();checks=logic;
bridge_logic=check_inverter_logic();
logic_names=fieldnames(bridge_logic);
for logic_index=1:numel(logic_names),checks.(logic_names{logic_index})=bridge_logic.(logic_names{logic_index});end
z=load(fullfile(folder,'nominal.mat'),'r');base=z.r;
r=run_system_case(cases(1),q,q.Ts_power_s/2);fine=r;
save(fullfile(folder,'resolution_fine.mat'),'r');
assert(base.metrics.Pass && fine.metrics.Pass,'SYS:ResolutionHealth','Both resolutions must operate normally.');
checks.BaseStep_s=base.power_step_s;checks.FineStep_s=fine.power_step_s;
checks.PowerChange_percent=100*abs(fine.metrics.GridPowerMeter_W-base.metrics.GridPowerMeter_W)/base.metrics.GridPowerMeter_W;
checks.EfficiencyChange_percentagePoints=abs(fine.metrics.ModelEfficiency_percent-base.metrics.ModelEfficiency_percent);
checks.BusMeanChange_percent=100*abs(fine.metrics.BusMean_V-base.metrics.BusMean_V)/base.metrics.BusMean_V;
checks.BusRippleChange_percent=100*abs(fine.metrics.BusRipple_Vpp-base.metrics.BusRipple_Vpp)/base.metrics.BusRipple_Vpp;
checks.THDChange_percentagePoints=abs(fine.metrics.THD40_percent-base.metrics.THD40_percent);
checks.BroadbandChange_percentagePoints=abs(fine.metrics.BroadbandDistortion_percent-base.metrics.BroadbandDistortion_percent);
checks.ResolutionTolerancePassed=checks.PowerChange_percent<0.5 && checks.EfficiencyChange_percentagePoints<0.3 && ...
    checks.BusMeanChange_percent<0.2 && checks.BusRippleChange_percent<10 && ...
    checks.THDChange_percentagePoints<0.75 && checks.BroadbandChange_percentagePoints<1;
assert(checks.ResolutionTolerancePassed,'SYS:Resolution','Resolution engineering tolerance exceeded.');
% Compare energy-derived stage losses with independently integrated known R.
checks.ESRLossResidual_W=abs(base.metrics.DCbusLoss_W-base.metrics.ESRResistiveLoss_W);
checks.FilterLossResidual_W=abs(base.metrics.FilterLoss_W-base.metrics.FilterResistiveLoss_W);
checks.EnergyAccountingPassed=checks.ESRLossResidual_W<0.03 && checks.FilterLossResidual_W<0.1 && ...
    abs(base.metrics.StoredEnergyChange_W)<2 && base.metrics.AccountedLoss_W>0;
assert(checks.EnergyAccountingPassed,'SYS:Energy','Energy-derived losses disagree with known resistors.');
% Verify actual electrical topology, not just the displayed annotation.
mdl='grid_inverter_system';load_system(fullfile(root,[mdl '.slx']));
parent=[mdl '/Real_two_stage_power_circuit'];
sources=find_system(parent,'LookUnderMasks','none','SearchDepth',1, ...
    'ReferenceBlock','spsControlledVoltageSourceLib/Controlled Voltage Source');
checks.TwoPhysicalSourcesPassed=numel(sources)==2 && ...
    getSimulinkBlockHandle([parent '/DC100V_input'])>0 && getSimulinkBlockHandle([parent '/Ideal_AC_grid'])>0;
assert(checks.TwoPhysicalSourcesPassed,'SYS:Sources','Expect only low-voltage input and AC grid sources.');
% Fresh default saved SLX run from a folder without the source search path.
oldpwd=pwd;oldpath=path;restore=onCleanup(@() restore_environment(oldpwd,oldpath));
isodir=fullfile(folder,'standalone_workspace');if ~isfolder(isodir),mkdir(isodir);end
close_system(mdl,0);cd(isodir);
parts=strsplit(path,pathsep);if any(strcmpi(parts,root)),rmpath(root);end
load_system(fullfile(root,[mdl '.slx']));out=sim(mdl);
t=out.system_fast_log.Time(:);x=squeeze(out.system_fast_log.Data);if size(x,1)~=numel(t),x=x';end
idx=find(t>=q.stop_s-0.2-1e-10,1);ee=(x(end,25:26)-x(idx,25:26))/0.2;
checks.StandalonePower_W=ee(2);checks.StandaloneModelEfficiency_percent=100*ee(2)/ee(1);
checks.StandalonePassed=abs(ee(2)-700)<14 && checks.StandaloneModelEfficiency_percent>90 && ...
    all(x(:,20)==1) && all(all(x(:,21:24)==0));
assert(checks.StandalonePassed,'SYS:Standalone','Saved integrated model failed isolated execution.');
clear restore
writetable(struct2table(checks),fullfile(folder,'additional_checks.csv'));
save(fullfile(folder,'additional_checks.mat'),'checks');
fprintf('Integrated logic, energy accounting, resolution and isolated SLX passed.\n');
end
function restore_environment(folder,searchpath),cd(folder);path(searchpath);end
