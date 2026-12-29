function cases = inverter_cases()
%INVERTER_CASES Independent inverter test specifications, no hidden PLL truth.
a=inverter_params();
base=struct('name','nominal','grid_cfg',a.grid_cfg,'profile_cfg',a.profile_cfg, ...
    'stop_s',a.stop_s,'event_s',NaN);
cases=repmat(base,10,1);
cases(2).name='power_up';cases(2).profile_cfg(1:3)=[350;700;0.6];cases(2).event_s=0.6;
cases(3).name='power_down';cases(3).profile_cfg(1:3)=[700;350;0.6];cases(3).event_s=0.6;
cases(4).name='grid_plus5pct';cases(4).grid_cfg(8:9)=[231;0.6];cases(4).event_s=0.6;
cases(5).name='frequency_45';cases(5).grid_cfg(3:4)=[45;0.6];cases(5).event_s=0.6;
cases(6).name='frequency_55';cases(6).grid_cfg(3:4)=[55;0.6];cases(6).event_s=0.6;
cases(7).name='phase_plus10deg';cases(7).grid_cfg(6:7)=[10*pi/180;0.6];cases(7).event_s=0.6;
cases(8).name='bus_380V';cases(8).profile_cfg(5:6)=[380;0.6];cases(8).event_s=0.6;
cases(9).name='grid_200V';cases(9).grid_cfg([1,8])=[200;200];
cases(10).name='grid_240V';cases(10).grid_cfg([1,8])=[240;240];
end
