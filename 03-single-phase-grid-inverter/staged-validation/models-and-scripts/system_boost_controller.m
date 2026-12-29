function y = system_boost_controller(t, meas, cfg, fast_fault)
%SYSTEM_BOOST_CONTROLLER Original cascade plus explicit light-load PWM skip.
%#codegen
% A CCM duty feedforward alone continues pumping charge in DCM at no load.
% Stop pulses when the voltage loop requests almost zero current and the
% measured bus is at its ramp reference. Keep hardware-fast trip independent.
y=boost_core(t,meas,cfg,fast_fault);
if y(8)==0 && y(2)<0.15 && meas(2)>y(3)-0.5
    y(1)=0;
end
end

function y = boost_core(t, meas, cfg, fast_fault)
%BOOST_CONTROLLER Discrete voltage/current cascade for the independent boost.
%#codegen
% Call exactly once every Ts_ctrl, starting at t = 0. Measurements contain
% completed PWM-period averages: meas = [vin_V; vbus_V; iL_A]. The model adds
% one Ts_ctrl Unit Delay between this duty command and BOOST_PWM.
% cfg = [Ts_ctrl; Ts_v; Vtarget; Tsoft; Vin_initial; Kpv; Kiv; Kdv;
%        Tf_derivative; Kpi_VperA; Kii_VperAs; IrefMax; Dmin; Dmax;
%        Itrip; Vtrip; Vdiode; ReadyTol; ReadyDwell].
% y = [duty; iref_A; vref_V; v_error_V; i_error_A; ref_limited;
%      ready; trip]. Flags are doubles containing zero or one.
% Both PI integrators use conditional anti-windup. The voltage derivative
% acts on measured voltage, with a first-order filter, to avoid reference
% derivative kick. Kdv = 0 is the explicitly supported PI special case.
% Trip is latched until t = 0 resets the simulation. This function does not
% implement or claim an uncharged-capacitor/precharge circuit.

persistent z
if isempty(z)
    z = zeros(10, 1);
end
% z: voltage integral, current integral, held iref, filtered dv/dt,
% previous outer-loop voltage, trip, ready count, held ref-limit flag,
% initialized flag, previous outer-loop tick.
reset_now = t == 0 || z(9) == 0;
if reset_now
    z(:) = 0;
    z(5) = meas(2);
    z(9) = 1;
    z(10) = -1;
end

ts = cfg(1);
outer_steps = max(1, round(cfg(2) / ts));
outer_ts = outer_steps * ts;
control_tick = round(t / ts);
vin = meas(1);
vbus = meas(2);
iL = meas(3);

if cfg(4) > 0
    ramp_fraction = min(1, max(0, t / cfg(4)));
else
    ramp_fraction = 1;
end
vref = cfg(5) + (cfg(3) - cfg(5)) * ramp_fraction;
v_error = vref - vbus;

if fast_fault ~= 0 || abs(iL) >= cfg(15) || vbus >= cfg(16)
    z(6) = 1;
end

duty = 0;
iref = 0;
i_error = -iL;
ref_limited = 1;
ready = 0;
if z(6) == 0
    if mod(control_tick, outer_steps) == 0 && z(10) ~= control_tick
        if reset_now
            measured_slope = 0;
        else
            measured_slope = (vbus - z(5)) / outer_ts;
        end
        filter_time = max(0, cfg(9));
        filter_weight = outer_ts / (filter_time + outer_ts);
        z(4) = z(4) + filter_weight * (measured_slope - z(4));
        z(5) = vbus;
        z(10) = control_tick;

        integral_increment = cfg(7) * outer_ts * v_error;
        trial_integral = z(1) + integral_increment;
        trial_reference = cfg(6)*v_error + trial_integral - cfg(8)*z(4);
        deeper_upper = trial_reference > cfg(12) && integral_increment > 0;
        deeper_lower = trial_reference < 0 && integral_increment < 0;
        if ~(deeper_upper || deeper_lower)
            z(1) = trial_integral;
        end
        raw_reference = cfg(6)*v_error + z(1) - cfg(8)*z(4);
        z(3) = max(0, min(cfg(12), raw_reference));
        z(8) = double(raw_reference < 0 || raw_reference > cfg(12) || ...
            deeper_upper || deeper_lower);
    end

    iref = z(3);
    i_error = iref - iL;
    denominator = max(1, vbus + cfg(17));
    duty_feedforward = 1 - vin / denominator;
    integral_increment = cfg(11) * ts * i_error;
    trial_integral = z(2) + integral_increment;
    trial_duty = duty_feedforward + ...
        (cfg(10)*i_error + trial_integral) / denominator;
    deeper_upper = trial_duty > cfg(14) && integral_increment > 0;
    deeper_lower = trial_duty < cfg(13) && integral_increment < 0;
    if ~(deeper_upper || deeper_lower)
        z(2) = trial_integral;
    end
    raw_duty = duty_feedforward + (cfg(10)*i_error + z(2)) / denominator;
    duty = max(cfg(13), min(cfg(14), raw_duty));
    ref_limited = z(8);

    % N qualifying sample instants span only (N-1)*Ts seconds.
    ready_samples = max(1, ceil(cfg(19) / ts) + 1);
    if ramp_fraction >= 1 && abs(vbus - cfg(3)) < cfg(18)
        z(7) = min(z(7) + 1, ready_samples);
    else
        z(7) = 0;
    end
    ready = double(z(7) >= ready_samples);
else
    % Integrators remain frozen after trip; only an explicit reset clears it.
    z(3) = 0;
    z(7) = 0;
    z(8) = 1;
end

y = [duty; iref; vref; v_error; i_error; ref_limited; ready; z(6)];
end
