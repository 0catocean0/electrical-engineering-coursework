function y = inverter_profile(t,cfg)
%INVERTER_PROFILE Power command and independent DC source test profile.
%#codegen
p = cfg(1);
v = cfg(4);
if t >= cfg(3), p = cfg(2); end
if t >= cfg(6), v = cfg(5); end
y = [p;v];
end
