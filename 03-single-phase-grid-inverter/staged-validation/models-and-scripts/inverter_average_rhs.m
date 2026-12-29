function y = inverter_average_rhs(x,m,vg,vdc,cfg)
%INVERTER_AVERAGE_RHS LCL differential equations; x=[i1;ig;vC].
%#codegen
ic=x(1)-x(2);
node=x(3)+cfg(6)*ic;
vab=m*vdc-cfg(7)*x(1);
dx1=(vab-node-cfg(2)*x(1))/cfg(1);
dx2=(node-vg-cfg(4)*x(2))/cfg(3);
dxc=ic/cfg(5);
% [dx(3); measured i1,ig,ic,vab]. PCC voltage comes from independent grid.
y=[dx1;dx2;dxc;x(1);x(2);ic;vab];
end
