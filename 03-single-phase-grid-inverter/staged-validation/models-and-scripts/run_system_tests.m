function summary = run_system_tests()
%RUN_SYSTEM_TESTS Rebuild and run the complete native two-stage converter.
root=fileparts(mfilename('fullpath'));outdir=fullfile(root,'results_system');
if ~isfolder(outdir),mkdir(outdir);end
fid=fopen(fullfile(outdir,'validation_status.txt'),'w');fprintf(fid,'RUNNING\n');fclose(fid);
build_grid_system();q=system_params();cases=system_cases();metrics=[];
for k=1:numel(cases)
    r=run_system_case(cases(k),q);save(fullfile(outdir,[r.name '.mat']),'r');
    m=rmfield(r.metrics,{'harmonic_orders','harmonic_rms_A'});
    if isempty(metrics),metrics=m;else,metrics(end+1)=m;end %#ok<AGROW>
    summary=struct2table(metrics);writetable(summary,fullfile(outdir,'system_metrics.csv'));
end
assert(all(summary.Pass),'SYS:Failed','Inspect integrated test metrics.');
fprintf('ALL %d real two-stage system cases passed.\n',height(summary));
end
