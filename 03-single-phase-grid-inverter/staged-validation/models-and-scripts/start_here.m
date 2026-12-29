% START_HERE Build, test, and open the independent PLL model.
% In MATLAB, set Current Folder to this script's folder and click Run.
% No hardware or STM32 support package is required for this stage.
pll_stage1_metrics = run_pll_tests();
disp(pll_stage1_metrics);
open_system('pll_test');
% Refresh scopes with the saved default case after the independent cases.
pll_interactive_output = sim('pll_test', 'ReturnWorkspaceOutputs', 'on');
open_system('pll_test/Phase_error_scope');
