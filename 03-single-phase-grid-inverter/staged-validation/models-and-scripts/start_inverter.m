%START_INVERTER Reproduce all independent inverter simulations and checks.
inverter_summary=run_inverter_validation();
disp(inverter_summary(:,{'Model','Case','ActivePower_W','TruePF','THD40_percent','Pass'}));
open_system('inverter_switching_test');
open_system('inverter_switching_test/Full_bridge_and_LCL');
open_system('inverter_switching_test/Grid_current_scope');
