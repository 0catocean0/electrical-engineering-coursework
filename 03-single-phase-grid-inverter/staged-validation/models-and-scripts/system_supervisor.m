function y = system_supervisor(t,meas,pll,pcommand,cfg,fault)
%SYSTEM_SUPERVISOR Measured-voltage/PLL based zero-cross grid admission.
%#codegen
% meas=[completed-PWM mean Vbus; actual PCC voltage; LCL node voltage].
% y=[admitted power W; grid switch; state; latched system trip].
% PLL/grid true phase is never provided. Once admitted, an unlock transient
% does not reset the PR or disconnect a normally operating current loop.
persistent z
if isempty(z),z=zeros(5,1);end % connected,close time,ready count,trip,match^2
if t<cfg(1)/2,z(:)=0;end
if fault~=0 || meas(1)>=cfg(10) || (z(1)>0 && meas(1)<cfg(9))
    z(4)=1;
end
% Low-pass mean-square voltage mismatch must qualify throughout the dwell;
% a single coincident zero crossing is insufficient proof of pre-synchronism.
z(5)=z(5)+cfg(1)/0.02*((meas(3)-meas(2))^2-z(5));
ready=meas(1)>=cfg(3) && meas(1)<=cfg(4) && pll(7)>0 && sqrt(z(5))<cfg(7);
if ready,z(3)=z(3)+1;else,z(3)=0;end
state=0;admitted=0;
if z(4)==0
    if z(1)==0 && z(3)>=ceil(cfg(5)/cfg(1))+1 && t>=cfg(2)
        state=1;
        if abs(meas(2))<cfg(6) && abs(meas(3)-meas(2))<cfg(7)
            z(1)=1;z(2)=t;
        end
    end
    if z(1)>0
        state=2;
        if t-z(2)>=cfg(8),admitted=max(0,pcommand);state=3;end
    end
else
    z(1)=0;state=4;
end
y=[admitted;z(1);state;z(4)];
end
