function summary = run_system_validation()
%RUN_SYSTEM_VALIDATION All integrated main/additional checks and plots.
root=fileparts(mfilename('fullpath'));folder=fullfile(root,'results_system');
if ~isfolder(folder),mkdir(folder);end
status=fullfile(folder,'validation_status.txt');write_status(status,'RUNNING');
try
    summary=run_system_tests();
    check_system_details();
    plot_system_results();
    write_system_report();
    write_status(status,'PASSED');
catch err
    write_status(status,['FAILED: ' err.message]);rethrow(err);
end
end
function write_status(file,message)
id=fopen(file,'w');assert(id>=0,'SYS:StatusFile','Cannot write validation status.');
guard=onCleanup(@() fclose(id));fprintf(id,'%s\n%s\n',message,datestr(now,31));
end
