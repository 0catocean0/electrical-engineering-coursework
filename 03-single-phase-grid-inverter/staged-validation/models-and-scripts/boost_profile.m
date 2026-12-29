function y = boost_profile(t, cfg)
%BOOST_PROFILE Input-voltage changes and a switched resistive load branch.
%#codegen
% cfg=[Vin0;Vin1;tVin1;Vin2;tVin2;load0;load1;tLoad].
% One load branch is always connected; load_on adds the equal second branch.
vin = cfg(1);
if t >= cfg(3)
    vin = cfg(2);
end
if t >= cfg(5)
    vin = cfg(4);
end
load_on = cfg(6);
if t >= cfg(8)
    load_on = cfg(7);
end
y = [vin; load_on];
end
