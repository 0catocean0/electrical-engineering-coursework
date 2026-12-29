function y = inverter_controller(t,meas,pll,power_command,cfg,fault)
% 逆变器侧准 PR 电流闭环及电容支路电流补偿。
%#codegen
% 输入测量量为 PCC 电压、逆变侧电流、电容电流和母线电压。
% 输出调制度、电流参考、误差、谐振电压、使能、限幅标志和限斜率功率。
% 准 PR 谐振项为 Kr*2*wc*s/(s^2+2*wc*s+w0^2)，采用双线性变换。
% 谐振系数由上一拍 PLL 估计频率更新。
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
% 按 LCL 节点电流关系，逆变侧电流等于并网电流与电容电流之和。
% 对参考值加入电容电流，得到逆变器侧跟踪目标。
inverter_reference=iref+meas(3);
error=inverter_reference-meas(2);
w=2*pi*max(40,min(60,z(8)));
wc=cfg(4);
% 预畸变使离散谐振中心与估计网频一致。
k=w/tan(w*ts/2);
a0=k*k+2*wc*k+w*w;
a1=2*(w*w-k*k);
a2=k*k-2*wc*k+w*w;
b0=2*cfg(3)*wc*k;
res=(b0*(error-z(2))-a1*z(3)-a2*z(4))/a0;
% 低频 RL 前馈减小准 PR 的跟踪误差。
% 单桥臂的死区压降约为 Vdc*td/Tsw*sign(i1)。
% 两桥臂单极性调制时，桥端电压偏差约为其两倍。
% 用并网电流参考与 PLL 估计的电容基波电流判断补偿极性。
% 这样可以减小过零附近开关纹波和反馈耦合的影响。
i1_fundamental=iref+cfg(14)*2*pi*pll(2)*sqrt(2)*vrms*cos(pll(1));
deadtime_feed=cfg(12)*meas(4)*max(-1,min(1,i1_fundamental/cfg(13)));
feed=meas(1)+cfg(9)*iref+cfg(8)*(iref-z(6))/ts+deadtime_feed;
unsat=feed+cfg(2)*error+res;
limit=cfg(5)*max(1,meas(4));
voltage=max(-limit,min(limit,unsat));
saturated=abs(unsat)>limit;
% 电压限幅时通过回算限制谐振状态。
if saturated, res=res+0.2*(voltage-unsat); end
if fault ~= 0
    voltage=0; res=0; z(5)=0; iref=0; error=meas(3)-meas(2);
end
y=[voltage/max(1,meas(4));iref;error;res;double(t>=cfg(6) && fault==0); ...
    double(saturated);z(5)];
z(2)=z(1); z(1)=error;
z(4)=z(3); z(3)=res;
z(6)=iref;
z(8)=pll(2);
end
