% RUN_STAGE1_VALIDATION Run the suite and leave a persistent completion record.
% This script is also a safe batch/MCP entry point if console transport times
% out: results/validation_status.txt records actual success or an error report.
stage1_root = fileparts(mfilename('fullpath'));
addpath(stage1_root);
stage1_results = fullfile(stage1_root, 'results');
if ~isfolder(stage1_results)
    mkdir(stage1_results);
end
stage1_status_file = fullfile(stage1_results, 'validation_status.txt');
stage1_fid = fopen(stage1_status_file, 'w', 'n', 'UTF-8');
fprintf(stage1_fid, 'RUNNING\n');
fclose(stage1_fid);
try
    stage1_summary = run_pll_tests();
    disp(stage1_summary);
    stage1_fid = fopen(stage1_status_file, 'w', 'n', 'UTF-8');
    fprintf(stage1_fid, 'PASSED\nCases: %d\nMATLAB: %s\n', height(stage1_summary), version);
    fclose(stage1_fid);
catch stage1_error
    stage1_fid = fopen(stage1_status_file, 'w', 'n', 'UTF-8');
    fprintf(stage1_fid, 'FAILED\n%s\n', getReport(stage1_error, 'extended', 'hyperlinks', 'off'));
    fclose(stage1_fid);
    rethrow(stage1_error);
end
