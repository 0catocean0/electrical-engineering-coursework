function summary = run_inverter_tests(mode)
%RUN_INVERTER_TESTS Real averaged/native simulations and auditable outputs.
if nargin<1,mode='all';end
root=fileparts(mfilename('fullpath'));outdir=fullfile(root,'results_inverter');
if ~isfolder(outdir),mkdir(outdir);end
build_inverter_test(mode);a=inverter_params();cases=inverter_cases();
types={'average','switching'};
if ~strcmp(mode,'all'),types={mode};end
metrics=[];
for mi=1:numel(types)
    for ci=1:numel(cases)
        r=run_inverter_case(types{mi},cases(ci),a);
        save(fullfile(outdir,[r.model '_' r.name '.mat']),'r');
        m=rmfield(r.metrics,{'harmonic_orders','harmonic_rms_A'});
        if isempty(metrics),metrics=m;else,metrics(end+1)=m;end %#ok<AGROW>
        summary=struct2table(metrics);
        writetable(summary,fullfile(outdir,['inverter_metrics_' mode '.csv']));
    end
end
assert(all(summary.Pass),'INV:TestsFailed','See individual metrics and waveforms.');
fprintf('ALL %d inverter main cases passed.\n',height(summary));
end
