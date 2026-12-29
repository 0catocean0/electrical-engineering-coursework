function y = system_supervisor(t,meas,pll,pcommand,cfg,fault)
% 根据实测网压和锁相状态控制过零并网。
%#codegen
% 测量输入为上一 PWM 周期母线平均电压、PCC 电压和 LCL 节点电压。
% 输出允许的有功指令、并网开关、流程状态和故障锁存。
% 合闸判断使用锁相状态和实测量。
% 并网后短时失锁时，电流闭环继续运行。
persistent z
if isempty(z),z=zeros(5,1);end % 并网标志、合闸时刻、就绪计数、故障和压差均方值
if t<cfg(1)/2,z(:)=0;end
if fault~=0 || meas(1)>=cfg(10) || (z(1)>0 && meas(1)<cfg(9))
    z(4)=1;
end
% 预同步时对两侧压差平方低通滤波。
% 压差和锁相条件需持续满足规定时长。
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
