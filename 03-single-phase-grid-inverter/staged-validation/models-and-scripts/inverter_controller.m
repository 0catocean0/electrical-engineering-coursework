function y = inverter_controller(t,meas,pll,power_command,cfg,fault)
%INVERTER_CONTROLLER Grid-current quasi-PR and voltage feedforward.
%#codegen
% meas=[vPCC; i_grid; i_inverter; Vdc]; pll is sogi_pll's 7-vector.
% y=[modulation; iref; error; resonant_V; enabled; saturated; P_slew_W].
% The PR is Kr*2*wc*s/(s^2+2*wc*s+w0^2), bilinear discretization.
% Coefficients adapt to the PREVIOUS measured PLL frequency, not grid truth.
persistent z
if isempty(z), z=zeros(8,1); end
if t < cfg(1)/2, z(:)=0; z(8)=50; end
ts=cfg(1);
target=0;
if t >= cfg(6), target=max(0,min(800,power_command)); end
delta=max(-cfg(7)*ts,min(cfg(7)*ts,target-z(5)));
z(5)=z(5)+delta;
vrms=max(100,pll(3));
iref=sqrt(2)*z(5)/vrms*sin(pll(1));
error=iref-meas(2);
w=2*pi*max(40,min(60,z(8)));
wc=cfg(4);
% Prewarp resonance so its discrete center is the estimated grid frequency.
k=w/tan(w*ts/2);
a0=k*k+2*wc*k+w*w;
a1=2*(w*w-k*k);
a2=k*k-2*wc*k+w*w;
b0=2*cfg(3)*wc*k;
res=(b0*(error-z(2))-a1*z(3)-a2*z(4))/a0;
% Inverse low-frequency RL model reduces the finite quasi-PR tracking error.
% Each bridge leg loses approximately Vdc*td/Tsw*sign(i1). The two-leg
% unipolar bridge loses twice this amount. Estimate the fundamental inverter
% current from the grid-current reference plus the PLL capacitor current.
% Avoid both ripple aliasing and a positive-feedback sign decision using ig.
i1_fundamental=iref+cfg(14)*2*pi*pll(2)*sqrt(2)*vrms*cos(pll(1));
deadtime_feed=cfg(12)*meas(4)*max(-1,min(1,i1_fundamental/cfg(13)));
feed=meas(1)+cfg(9)*iref+cfg(8)*(iref-z(6))/ts+deadtime_feed;
unsat=feed+cfg(2)*error+res;
limit=cfg(5)*max(1,meas(4));
voltage=max(-limit,min(limit,unsat));
saturated=abs(unsat)>limit;
% Back-calculation limits resonant state during voltage saturation.
if saturated, res=res+0.2*(voltage-unsat); end
if fault ~= 0
    voltage=0; res=0; z(5)=0; iref=0; error=-meas(2);
end
y=[voltage/max(1,meas(4));iref;error;res;double(t>=cfg(6) && fault==0); ...
    double(saturated);z(5)];
z(2)=z(1); z(1)=error;
z(4)=z(3); z(3)=res;
z(6)=iref;
z(8)=pll(2);
end
