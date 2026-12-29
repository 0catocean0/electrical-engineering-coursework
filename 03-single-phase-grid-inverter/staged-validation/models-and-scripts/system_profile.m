function y = system_profile(t,cfg)
%SYSTEM_PROFILE External DC input and requested grid power; no synthetic bus.
%#codegen
p=cfg(1);vin=cfg(4);
if t>=cfg(3),p=cfg(2);end
if t>=cfg(6),vin=cfg(5);end
if t>=cfg(8),vin=cfg(7);end
y=[p;vin];
end
