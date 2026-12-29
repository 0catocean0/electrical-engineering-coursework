%START_SYSTEM Reproduce the native two-stage converter and all validation.
system_summary=run_system_validation();
disp(system_summary(:,{'Case','GridPowerMeter_W','ModelEfficiency_percent','TruePF','THD40_percent','Pass'}));
open_system('grid_inverter_system');open_system('grid_inverter_system/Real_two_stage_power_circuit');
open_system('grid_inverter_system/Real_bus_voltage_scope');open_system('grid_inverter_system/Grid_current_scope');
