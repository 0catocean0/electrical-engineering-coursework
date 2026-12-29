function y = system_extrema(t,x,boost_fault,inv_fault,system_trip,vin,cfg)
%SYSTEM_EXTREMA Full-step extrema and physical stored energy.
%#codegen
% x=[i1;ig;ic;vAB;vg;Vbus;iL;Idc_bridge;Idiode;vLCLnode].
% y=[peaks6;Etotal;Eboost_L;Edc_C;Elcl;integrated powers8].
% Integrate at the solver step, avoiding 1-us decimation bias in efficiency.
persistent z energies previous_power previous_t
if isempty(z),z=zeros(6,1);energies=zeros(8,1);previous_power=zeros(8,1);previous_t=0;end
if t==0,z(:)=0;z(5)=x(6);energies(:)=0;previous_power(:)=0;previous_t=0;end
z(1)=max(z(1),abs(x(7)));z(2)=max(z(2),abs(x(1)));
z(3)=max(z(3),abs(x(2)));z(4)=max(z(4),x(6));z(5)=min(z(5),x(6));
z(6)=max(z(6),double(boost_fault~=0 || inv_fault~=0 || system_trip~=0));
vc_dc=x(6)-cfg(3)*(x(9)-x(8));
vc_lcl=x(10)-cfg(7)*x(3);
eb=0.5*cfg(1)*x(7)^2;edc=0.5*cfg(2)*vc_dc^2;
elcl=0.5*(cfg(4)*x(1)^2+cfg(5)*x(2)^2+cfg(6)*vc_lcl^2);
powers=[vin*x(7);x(5)*x(2);x(6)*x(9);x(6)*x(8);x(4)*x(1); ...
    cfg(3)*(x(9)-x(8))^2;cfg(9)*x(7)^2; ...
    cfg(10)*x(1)^2+cfg(11)*x(2)^2+cfg(7)*x(3)^2+cfg(12)*x(2)^2];
if t>previous_t
    energies=energies+0.5*(previous_power+powers)*(t-previous_t);
end
previous_t=t;previous_power=powers;
y=[z;eb+edc+elcl;eb;edc;elcl;energies];
end
