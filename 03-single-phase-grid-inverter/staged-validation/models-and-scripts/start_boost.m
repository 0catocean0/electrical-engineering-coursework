% START_BOOST Rebuild and validate the complete independent Boost stage.
% Set MATLAB Current Folder to this file's directory, then click Run.
% Tests take several minutes and update results_boost, not the earlier PLL data.
boost_stage_metrics=run_boost_tests('all');
boost_detail_checks=check_boost_details();
disp(boost_stage_metrics);
disp(boost_detail_checks);
open_system('boost_switching_test');
set_param('boost_switching_test','ZoomFactor','FitSystem');
open_system('boost_switching_test/Boost_power_stage');
open_system('boost_switching_test/Bus_voltage_scope');
