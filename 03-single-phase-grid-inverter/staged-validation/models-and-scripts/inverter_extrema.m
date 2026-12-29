function y = inverter_extrema(t,i1,ig,fault,shoot)
%INVERTER_EXTREMA Full-run solver-rate current extrema and fault history.
%#codegen
persistent z
if isempty(z), z=zeros(4,1); end
if t==0, z(:)=0; end
z(1)=max(z(1),abs(i1));z(2)=max(z(2),abs(ig));
z(3)=max(z(3),fault);z(4)=max(z(4),shoot);
y=z;
end
