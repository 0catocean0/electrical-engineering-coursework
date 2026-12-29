function summary = run_inverter_validation()
%RUN_INVERTER_VALIDATION Full third-stage validation with durable status.
root=fileparts(mfilename('fullpath'));outdir=fullfile(root,'results_inverter');
if ~isfolder(outdir),mkdir(outdir);end
status=fullfile(outdir,'validation_status.txt');write_status(status,'RUNNING');
try
    summary=run_inverter_tests('all');
    check_inverter_details();
    plot_inverter_results();
    write_status(status,'PASSED');
catch err
    write_status(status,['FAILED: ' err.message]);rethrow(err);
end
end
function write_status(file,message)
id=fopen(file,'w');assert(id>=0,'INV:StatusFile','Cannot write status.');
guard=onCleanup(@() fclose(id));fprintf(id,'%s\n%s\n',message,datestr(now,31));
end
