function y = boost_average_rhs(x, duty, vin, load_on, cfg)
%BOOST_AVERAGE_RHS Averaged boost dynamics with conduction loss and capacitor ESR.
%#codegen
% x = [iL; vCap]: inductor current (A), ideal capacitor voltage (V).
% duty is the MOSFET on-time fraction, supplied in [0, 0.9].
% vin is the measured DC input voltage (V). load_on is 0 or 1 and connects
% a second resistive load branch when 1; it is not a power command.
% cfg = [L; rL; C; ESR; RonMos; RonDiode; Vdiode; Rbase; RonLoadSwitch].
% Units: L in H, C in F, all resistances in ohm, Vdiode in V.
% L, C and Rbase must be positive; loss parameters must be nonnegative.
% y = [diL/dt (A/s); dvCap/dt (V/s); vbus (V); load_current (A)].
%
% This is a continuous-conduction, PWM-period averaged approximation.
% The same period-average iL is used in both switch conduction intervals.
% Semiconductor switching loss and within-period current ripple are omitted.
% Blocking a negative derivative at zero current only approximates DCM;
% it does not model the diode conduction interval or switching waveforms.
% Use a separate physical switched circuit to validate these effects.
% The calling model integrates iL with lower saturation at zero and integrates
% vCap as a dynamic state; no ideal source imposes the output bus voltage.

iL = x(1);
vCap = x(2);
L = cfg(1);
rL = cfg(2);
C = cfg(3);
esr = cfg(4);
rMos = cfg(5);
rDiode = cfg(6);
vDiode = cfg(7);
rBase = cfg(8);
rLoadSwitch = cfg(9);

off_fraction = 1 - duty;
% One permanent load plus an identical resistor behind a lossy load switch.
conductance = 1 / rBase + load_on / (rBase + rLoadSwitch);

% Solve the series-ESR capacitor branch algebraically: vbus = vCap + ESR*iCap.
vbus = (vCap + esr * off_fraction * iL) / (1 + esr * conductance);
iCap = off_fraction * iL - conductance * vbus;

di = (vin - rL * iL - duty * rMos * iL ...
    - off_fraction * (vbus + vDiode + rDiode * iL)) / L;
dv = iCap / C;

% Prevent the averaged inductor current from being driven below zero.
if iL <= 0 && di < 0
    di = 0;
end

y = [di; dv; vbus; conductance * vbus];
end
