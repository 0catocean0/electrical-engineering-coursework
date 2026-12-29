function cases = system_cases()
% 列出整机验收工况及对应扰动。
q=system_params();base=struct('name','nominal','grid_cfg',q.grid_cfg, ...
    'profile_cfg',q.profile_cfg,'stop_s',q.stop_s,'events_s',[]);
cases=repmat(base,7,1);
cases(2).name='input90';cases(2).profile_cfg([4 5 7])=90;
cases(3).name='input110';cases(3).profile_cfg([4 5 7])=110;
cases(4).name='grid_plus5pct';cases(4).grid_cfg(8:9)=[231;1.2];cases(4).events_s=1.2;
cases(5).name='frequency45';cases(5).grid_cfg(3:4)=[45;1.2];cases(5).events_s=1.2;
cases(6).name='frequency55';cases(6).grid_cfg(3:4)=[55;1.2];cases(6).events_s=1.2;
cases(7).name='phase_plus10deg';cases(7).grid_cfg(6:7)=[10*pi/180;1.2];cases(7).events_s=1.2;
end
