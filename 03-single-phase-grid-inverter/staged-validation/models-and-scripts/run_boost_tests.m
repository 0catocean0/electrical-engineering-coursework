function summary = run_boost_tests(mode)
%RUN_BOOST_TESTS Validate averaged/SPS Boost models with actual simulation.
% MODE: 'average', 'switching' or 'all' (default). Saved data use a 20-us
% state log plus a final 2-ms full-rate waveform log to bound memory usage.
if nargin < 1
    mode = 'all';
end
root_dir = fileparts(mfilename('fullpath'));
out_dir = fullfile(root_dir, 'results_boost');
if ~isfolder(out_dir)
    mkdir(out_dir);
end
p = init_params();
b = p.boost;
if strcmp(mode,'replot')
    % Re-render saved records without repeating the electrical simulations.
    saved_models={'average','switching'};
    saved_cases=make_cases(b);
    saved_records=[];
    for mi=1:numel(saved_models)
        for ci=1:numel(saved_cases)
            stored=load(fullfile(out_dir,[saved_models{mi} '_' saved_cases(ci).name '.mat']),'r');
            plot_record(stored.r,b,out_dir);
            if isempty(saved_records)
                saved_records=stored.r;
            else
                saved_records(end+1)=stored.r; %#ok<AGROW>
            end
        end
    end
    plot_overview(saved_records,out_dir,'all');
    for mi=1:numel(saved_models)
        selected=strcmp({saved_records.model},saved_models{mi});
        plot_overview(saved_records(selected),out_dir,saved_models{mi});
    end
    summary=readtable(fullfile(out_dir,'boost_metrics_all.csv'));
    return
end
build_boost_test(mode);
models = {'average','switching'};
if ~strcmp(mode, 'all')
    models = {mode};
end
scenarios = make_cases(b);
metrics = repmat(blank_metrics(), 0, 1);
records = repmat(struct('name','','model','','time',[], 'data',[], ...
    'fast_time',[], 'fast_data',[], 'metrics',[]),0,1);
for model_index = 1:numel(models)
    model_type = models{model_index};
    mdl = ['boost_' model_type '_test'];
    for n = 1:numel(scenarios)
        s = scenarios(n);
        fprintf('RUN %s / %s\n', model_type, s.name);
        input = configured_input(mdl, s, b, b.Ts_power_s);
        timer = tic;
        output = sim(input);
        elapsed = toc(timer);
        [t,x] = unpack(output.get('boost_log'));
        [tf,xf] = unpack(output.get('boost_switch_log'));
        assert(size(x,2)==23 && size(xf,2)==9, 'BOOST:LogShape', 'Unexpected log width.');
        assert(all(isfinite(x(:))) && all(isfinite(xf(:))), 'BOOST:Nonfinite', 'NaN or Inf in logs.');
        assert(max(abs(diff(t)-b.Ts_control_s))<1e-9, 'BOOST:Timing', 'Unexpected control log period.');
        final_window = t >= s.stop_s-b.test_tail_s;
        % Integer-tick alignment rejects incomplete enable-boundary cycles.
        if strcmp(model_type,'switching')
            log_step=b.Ts_power_s;
        else
            log_step=b.Ts_control_s;
        end
        [tf,xf]=boost_trim_cycles(tf,xf,b.switching_Hz,log_step,s.stop_s);
        m = blank_metrics();
        m.Model = model_type;
        m.Case = s.name;
        m.RegulationRequired = ~s.overload;
        m.Runtime_s = elapsed;
        % Use full PWM cycles, not a phase-synchronous raw voltage sample.
        m.FinalBusMean_V = mean(xf(:,2));
        m.FinalBusRipple_Vpp = max(xf(:,2))-min(xf(:,2));
        m.PeakCurrent_A = max(x(:,21));
        m.PeakBus_V = max(x(:,22));
        m.FinalCurrentMean_A = mean(xf(:,3));
        m.FinalDutyMean = mean(x(final_window,6));
        m.ActualGateDuty = mean(xf(:,6));
        m.CurrentLimitFraction = mean(x(final_window,12));
        m.InputPower_W = mean(xf(:,1).*xf(:,3));
        m.LoadNetworkPower_W = mean(xf(:,2).*xf(:,4));
        m.ConductionModelEfficiency_percent = 100*m.LoadNetworkPower_W/m.InputPower_W;
        m.FinalReadyFraction = mean(x(final_window,13));
        normal_conditions = abs(x(:,18)-400)<=b.test_voltage_tolerance_V & ...
            x(:,14)==0 & x(:,16)==0 & t>=b.soft_start_s;
        before_event = t < min([s.events_s, s.stop_s]);
        m.StartupConfirmed_s = first_dwell(t(before_event), normal_conditions(before_event), ...
            b.test_dwell_s, b.Ts_control_s);
        recovery = NaN(size(s.events_s));
        for event_index=1:numel(s.events_s)
            after = t >= s.events_s(event_index);
            if event_index<numel(s.events_s)
                after = after & t < s.events_s(event_index+1);
            end
            lock_time = first_dwell(t(after), normal_conditions(after), ...
                b.test_dwell_s, b.Ts_control_s);
            recovery(event_index) = lock_time-s.events_s(event_index);
        end
        if ~isempty(recovery)
            m.WorstRecovery_s = max(recovery);
        end
        safe = max(x(:,14))==0 && max(x(:,16))==0 && ...
            m.PeakCurrent_A < b.fast_current_trip_A+0.10 && ...
            m.PeakBus_V < b.overvoltage_trip_V && ...
            max(x(:,8))<=b.current_reference_limit_A+1e-8 && ...
            min(x(:,6))>=b.duty_limits(1)-1e-8 && max(x(:,6))<=b.duty_limits(2)+1e-8;
        if s.overload
            m.Pass = safe && m.CurrentLimitFraction>0.90 && ...
                m.FinalBusMean_V < 400-b.test_voltage_tolerance_V && ...
                abs(m.FinalCurrentMean_A-b.current_reference_limit_A)<0.25 && ...
                all(abs(x(final_window,8)-b.current_reference_limit_A)<1e-6) && ...
                m.FinalReadyFraction==0;
        else
            recovery_ok = isempty(recovery) || ...
                (all(isfinite(recovery)) && all(recovery<=b.test_recovery_s));
            m.Pass = safe && isfinite(m.StartupConfirmed_s) && ...
                m.StartupConfirmed_s<=b.test_startup_s && recovery_ok && ...
                all(abs(x(final_window,18)-400)<=b.test_voltage_tolerance_V) && ...
                m.FinalBusRipple_Vpp<=b.test_ripple_limit_Vpp;
        end
        % Switching ripple is meaningful only for the switching model.
        if strcmp(model_type,'switching')
            points = round(1/(b.switching_Hz*b.Ts_power_s));
            cycles = floor(size(xf,1)/points);
            current_cycles = reshape(xf(1:points*cycles,3),points,cycles);
            m.MeanSwitchCycleRipple_App = mean(max(current_cycles,[],1)-min(current_cycles,[],1));
        end
        r = struct('name',s.name,'model',model_type,'time',t,'data',x, ...
            'fast_time',tf,'fast_data',xf,'metrics',m);
        metrics(end+1,1) = m; %#ok<AGROW>
        records(end+1,1) = r; %#ok<AGROW>
        fprintf('RESULT %s/%s pass=%d V=%.4f V ripple=%.4f Vpp peakI=%.4f A recovery=%.5f s runtime=%.1f s\n', ...
            model_type,s.name,m.Pass,m.FinalBusMean_V,m.FinalBusRipple_Vpp,m.PeakCurrent_A,m.WorstRecovery_s,elapsed);
        save(fullfile(out_dir,[model_type '_' s.name '.mat']), 'r', 's', 'b');
        writetable(struct2table(metrics),fullfile(out_dir,['boost_metrics_' mode '.csv']));
        plot_record(r,b,out_dir);
    end
end
summary = struct2table(metrics);
save(fullfile(out_dir,['boost_summary_' mode '.mat']),'summary','p','scenarios');
plot_overview(records,out_dir,mode);
if strcmp(mode,'all')
    plot_overview(records(strcmp({records.model},'switching')),out_dir,'switching');
    plot_overview(records(strcmp({records.model},'average')),out_dir,'average');
end
assert(all(summary.Pass),'BOOST:Acceptance','One or more Boost checks failed; results have been saved.');
fprintf('ALL %d %s BOOST CHECKS PASSED.\n',height(summary),upper(mode));
end

function cases = make_cases(b)
disabled=1e6;
base=struct('name','','profile',[100;100;disabled;100;disabled;1;1;disabled], ...
    'stop_s',0.90,'events_s',[],'overload',false,'branch_R',b.load_branch_R_ohm);
cases=repmat(base,7,1);
names={'nominal_100V','input_90V','input_110V','input_steps','load_350_to_700W', ...
    'load_700_to_350W','overload_current_limit'};
for n=1:numel(cases)
    cases(n).name=names{n};
end
cases(2).profile([1,2,4])=90;
cases(3).profile([1,2,4])=110;
cases(4).profile(2:5)=[90;0.90;110;1.20];
cases(4).stop_s=1.60;
cases(4).events_s=[0.90,1.20];
cases(5).profile(6:8)=[0;1;0.90];
cases(6).profile(6:8)=[1;0;0.90];
for n=[5,6]
    cases(n).stop_s=1.35;
    cases(n).events_s=0.90;
end
cases(7).profile([1,2,4])=90;
cases(7).branch_R=400^2/700; % Two branches: 1400 W rated at 400 V.
cases(7).overload=true;
cases(7).stop_s=1.20;
end

function input = configured_input(mdl,s,b,ts_power)
ctrl=b.controller_cfg;
ctrl(5)=s.profile(1);
sensor=[round(b.Ts_control_s/ts_power);s.profile(1);s.profile(1);0];
pwm=[b.switching_Hz;ts_power;b.fast_current_trip_A;b.overvoltage_trip_V];
plant=b.plant_cfg;
plant(8)=s.branch_R;
values=struct('profile_cfg',s.profile,'Vin_initial',s.profile(1), ...
    'Vdc_initial',s.profile(1),'IL_initial',0,'load_initial',s.profile(6), ...
    'controller_cfg',ctrl,'sensor_cfg',sensor,'pwm_cfg',pwm,'plant_cfg',plant, ...
    'Ts_power',ts_power,'T_stop',s.stop_s,'capture_start_s',s.stop_s-b.capture_window_s, ...
    'R_load_branch',s.branch_R,'duty_initial',0);
input=Simulink.SimulationInput(mdl);
names=fieldnames(values);
for j=1:numel(names)
    input=input.setVariable(names{j},values.(names{j}),'Workspace',mdl);
end
input=input.setModelParameter('ReturnWorkspaceOutputs','on');
end

function m=blank_metrics()
m=struct('Model','','Case','','RegulationRequired',true,'Runtime_s',NaN, ...
    'StartupConfirmed_s',NaN,'WorstRecovery_s',NaN,'FinalBusMean_V',NaN, ...
    'FinalBusRipple_Vpp',NaN,'PeakCurrent_A',NaN,'PeakBus_V',NaN, ...
    'FinalCurrentMean_A',NaN,'FinalDutyMean',NaN,'ActualGateDuty',NaN,'CurrentLimitFraction',NaN, ...
    'InputPower_W',NaN,'LoadNetworkPower_W',NaN,'ConductionModelEfficiency_percent',NaN, ...
    'FinalReadyFraction',NaN,'MeanSwitchCycleRipple_App',NaN,'Pass',false);
end

function [t,x]=unpack(log_data)
t=log_data.Time;
x=squeeze(log_data.Data);
if size(x,1)~=numel(t)
    x=x.';
end
end

function finish=first_dwell(t,condition,dwell,ts)
need=ceil(dwell/ts)+1;
count=0;
finish=NaN;
for k=1:numel(t)
    if condition(k)
        count=count+1;
        if count>=need
            finish=t(k);
            return
        end
    else
        count=0;
    end
end
end

function plot_record(r,b,out_dir)
fig=figure('Visible','off','Color','w','Position',[50 50 1050 850]);
cleaner=onCleanup(@() close(fig));
layout=tiledlayout(fig,4,1,'TileSpacing','compact','Padding','compact');
title(layout,strrep([r.model ' / ' r.name],'_',' '));
t=r.time;x=r.data;
nexttile;plot(t,x(:,18),t,x(:,9),'--','LineWidth',1.1);hold on;
yline(400+b.test_voltage_tolerance_V,'k:');yline(400-b.test_voltage_tolerance_V,'k:');
grid on;ylabel('Bus voltage (V)');legend('PWM-cycle average','Soft reference','Location','best');
nexttile;plot(t,x(:,19),t,x(:,8),'--','LineWidth',1.1);hold on;yline(12,'k:');
grid on;ylabel('Average current (A)');legend('Measured PWM average','Reference','Location','best');
nexttile;yyaxis left;plot(t,x(:,1),'LineWidth',1.1);ylabel('Input voltage (V)');
yyaxis right;plot(t,x(:,6),'LineWidth',1.1);ylabel('Duty');ylim([0,1]);grid on;
nexttile;plot(t,x(:,13),t,x(:,12),'--',t,x(:,16),':','LineWidth',1.1);
grid on;ylim([-0.1,1.2]);ylabel('Logic');xlabel('Time (s)');legend('Bus ready','Reference limited','Fast trip','Location','best');
exportgraphics(fig,fullfile(out_dir,[r.model '_' r.name '.png']),'Resolution',150);
end

function plot_overview(records,out_dir,mode)
fig=figure('Visible','off','Color','w','Position',[50 50 1150 760]);
cleaner=onCleanup(@() close(fig));
layout=tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
title(layout,['Boost ' mode ' validation']);
nexttile;labels={};
for n=1:numel(records)
    if any(strcmp(records(n).name,{'nominal_100V','input_90V','input_110V'}))
        plot(records(n).time,records(n).data(:,18),'LineWidth',1);hold on;
        labels{end+1}=strrep([records(n).model ' ' records(n).name],'_',' '); %#ok<AGROW>
    end
end
grid on;xlabel('Time (s)');ylabel('Bus voltage (V)');legend(labels,'Location','best','FontSize',8);
nexttile;labels={};
for n=1:numel(records)
    if any(strcmp(records(n).name,{'input_steps','load_350_to_700W','load_700_to_350W'}))
        plot(records(n).time,records(n).data(:,18),'LineWidth',1);hold on;
        labels{end+1}=strrep([records(n).model ' ' records(n).name],'_',' '); %#ok<AGROW>
    end
end
grid on;xlim([0.85,1.6]);xlabel('Time (s)');ylabel('Bus voltage (V)');legend(labels,'Location','best','FontSize',8);
nexttile;
nom=find(strcmp({records.name},'nominal_100V'),1,'last');
r=records(nom);plot(1e3*(r.fast_time-r.fast_time(1)),r.fast_data(:,3),'LineWidth',1);
grid on;xlim([0,0.2]);xlabel('Time in final capture (ms)');ylabel('Inductor current (A)');
nexttile;
r=records(end);plot(r.time,r.data(:,19),r.time,r.data(:,8),'--','LineWidth',1);
grid on;xlabel('Time (s)');ylabel('Overload current (A)');legend('Measured','12 A limited reference','Location','best');
exportgraphics(fig,fullfile(out_dir,['boost_overview_' mode '.png']),'Resolution',160);
end
