function checks = check_inverter_details(reuse_convergence)
%CHECK_INVERTER_DETAILS Logic, healthy step comparison and isolated SLX run.
% true reuses saved base/fine probes. Default reruns both for reproducibility.
if nargin<1,reuse_convergence=false;end
root=fileparts(mfilename('fullpath'));outdir=fullfile(root,'results_inverter');
if ~isfolder(outdir),mkdir(outdir);end
a=inverter_params();cases=inverter_cases();
logic=check_inverter_logic();
if reuse_convergence
    z=load(fullfile(outdir,'convergence_base.mat'),'rr');base=z.rr;
    z=load(fullfile(outdir,'convergence_fine.mat'),'rr');fine=z.rr;
else
    rr=run_inverter_case('switching',cases(1),a,a.Ts_power_s);
    save(fullfile(outdir,'convergence_base.mat'),'rr');base=rr;
    rr=run_inverter_case('switching',cases(1),a,a.Ts_power_s/2);
    save(fullfile(outdir,'convergence_fine.mat'),'rr');fine=rr;
end
assert(base.metrics.Pass && fine.metrics.Pass && ...
    abs(base.power_step_s-a.Ts_power_s)<1e-15 && ...
    abs(fine.power_step_s-a.Ts_power_s/2)<1e-15,'INV:StepHealth','Both steps must be healthy nominal runs.');
checks=logic;
checks.BaseStep_s=base.power_step_s;checks.FineStep_s=fine.power_step_s;
checks.PowerChange_percent=100*abs(fine.metrics.ActivePower_W-base.metrics.ActivePower_W)/base.metrics.ActivePower_W;
checks.CurrentRMSChange_percent=100*abs(fine.metrics.Irms_A-base.metrics.Irms_A)/base.metrics.Irms_A;
checks.THD40Change_percentagePoints=abs(fine.metrics.THD40_percent-base.metrics.THD40_percent);
checks.BroadbandChange_percentagePoints=abs(fine.metrics.BroadbandDistortion_percent-base.metrics.BroadbandDistortion_percent);
checks.StepComparisonPassed=checks.PowerChange_percent<0.5 && checks.CurrentRMSChange_percent<1 && ...
    checks.THD40Change_percentagePoints<0.5 && checks.BroadbandChange_percentagePoints<1;
assert(checks.StepComparisonPassed,'INV:Resolution','Step comparison exceeded engineering tolerances.');
% Isolate the saved SLX from project source/search path and do a fresh default
% simulation. Algorithms and parameters must be carried inside the model.
oldpwd=pwd;oldpath=path;
restore=onCleanup(@() restore_environment(oldpwd,oldpath));
isodir=fullfile(outdir,'standalone_workspace');if ~isfolder(isodir),mkdir(isodir);end
mdl='inverter_switching_test';
if bdIsLoaded(mdl),close_system(mdl,0);end
cd(isodir);
parts=strsplit(path,pathsep);
if any(strcmpi(parts,root)),rmpath(root);end
load_system(fullfile(root,[mdl '.slx']));
out=sim(mdl);
tt=out.inverter_fast_log.Time(:);xx=squeeze(out.inverter_fast_log.Data);
if size(xx,1)~=numel(tt),xx=xx';end
keep=tt>=a.stop_s-0.2-1e-10 & tt<a.stop_s-a.Ts_log_s/2;
power=mean(xx(keep,5).*xx(keep,2));
pf=power/sqrt(mean(xx(keep,5).^2)*mean(xx(keep,2).^2));
st=squeeze(out.inverter_log.Data);
if size(st,2)~=26,st=st';end
checks.StandalonePower_W=power;checks.StandaloneTruePF=pf;
checks.StandalonePassed=isfinite(power) && abs(power-700)<14 && pf>0.99 && ...
    max(st(:,25))==0 && max(st(:,26))==0;
assert(checks.StandalonePassed,'INV:Standalone','Saved model failed isolated execution.');
clear restore
writetable(struct2table(checks),fullfile(outdir,'additional_checks.csv'));
save(fullfile(outdir,'additional_checks.mat'),'checks');
fprintf('Inverter logic, resolution comparison and standalone SLX passed.\n');
end
function restore_environment(folder,searchpath)
cd(folder);path(searchpath);
end
