function y = inverter_pwm(t,m,i1,ig,cfg)
% 单极性 SPWM、桥臂互锁和故障锁存。
%#codegen
% 输出 A、B 两桥臂的上下门极、三角载波、故障和直通标志。
% 过流保护测量值延迟一拍，解除开关的代数环。
persistent state count trip
if isempty(state), state=-ones(2,1); count=zeros(2,1); trip=false; end
if t < cfg(2)/2, state(:)=-1; count(:)=0; trip=false; end
n=max(2,round(1/(cfg(1)*cfg(2))));
tick=round(t/cfg(2));
phase=mod(tick,n)/n;
carrier=1-4*abs(phase-0.5);
desired=[double(m>=carrier);double(-m>=carrier)];
dead=max(1,round(cfg(3)/cfg(2)));
trip=trip || abs(i1)>=cfg(4) || abs(ig)>=cfg(5);
g=zeros(4,1);
if ~trip
    for leg=1:2
        if state(leg)>=0 && state(leg)~=desired(leg)
            state(leg)=-1; count(leg)=dead;
        elseif state(leg)<0
            if count(leg)>0, count(leg)=count(leg)-1; end
            if count(leg)==0, state(leg)=desired(leg); end
        end
        if state(leg)>=0
            g(2*leg-1)=state(leg);
            g(2*leg)=1-state(leg);
        end
    end
end
y=[g;carrier;double(trip);g(1)*g(2)+g(3)*g(4)];
end
