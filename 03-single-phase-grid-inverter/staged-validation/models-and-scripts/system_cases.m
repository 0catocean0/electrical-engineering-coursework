function cases = system_cases()
%SYSTEM_CASES Whole converter input, power and grid disturbances.
q=system_params();base=struct('name','nominal','grid_cfg',q.grid_cfg, ...
    'profile_cfg',q.profile_cfg,'stop_s',q.stop_s,'events_s',[]);
cases=repmat(base,11,1);
cases(2).name='input90';cases(2).profile_cfg([4 5 7])=90;
cases(3).name='input110';cases(3).profile_cfg([4 5 7])=110;
cases(4).name='input_steps';cases(4).profile_cfg(5:8)=[90;1.2;110;1.6];cases(4).stop_s=2.6;cases(4).events_s=[1.2 1.6];
cases(5).name='power_up';cases(5).profile_cfg(1:3)=[350;700;1.2];cases(5).events_s=1.2;
cases(6).name='power_down';cases(6).profile_cfg(1:3)=[700;350;1.2];cases(6).events_s=1.2;
cases(7).name='grid_plus5pct';cases(7).grid_cfg(8:9)=[231;1.2];cases(7).events_s=1.2;
cases(8).name='frequency45';cases(8).grid_cfg(3:4)=[45;1.2];cases(8).events_s=1.2;
cases(9).name='frequency55';cases(9).grid_cfg(3:4)=[55;1.2];cases(9).events_s=1.2;
cases(10).name='phase_plus10deg';cases(10).grid_cfg(6:7)=[10*pi/180;1.2];cases(10).events_s=1.2;
cases(11).name='initial_phase90deg';cases(11).grid_cfg(5)=pi/2;
end
