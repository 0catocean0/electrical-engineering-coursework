% RUN_BOOST_VALIDATION Batch entry leaving a real completion/error record.
boost_root=fileparts(mfilename('fullpath'));
addpath(boost_root);
boost_results=fullfile(boost_root,'results_boost');
if ~isfolder(boost_results),mkdir(boost_results);end
boost_status=fullfile(boost_results,'validation_status.txt');
boost_file=fopen(boost_status,'w','n','UTF-8');fprintf(boost_file,'RUNNING\n');fclose(boost_file);
try
    boost_stage_summary=run_boost_tests('all');
    disp(boost_stage_summary);
    boost_file=fopen(boost_status,'w','n','UTF-8');
    fprintf(boost_file,'PASSED\nChecks: %d\nMATLAB: %s\n',height(boost_stage_summary),version);
    fclose(boost_file);
catch boost_error
    boost_file=fopen(boost_status,'w','n','UTF-8');
    fprintf(boost_file,'FAILED\n%s\n',getReport(boost_error,'extended','hyperlinks','off'));
    fclose(boost_file);
    rethrow(boost_error);
end
