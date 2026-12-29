function y = system_profile(t,cfg)
% 生成直流输入电压和请求并网功率。
%#codegen
p=cfg(1);vin=cfg(4);
if t>=cfg(3),p=cfg(2);end
if t>=cfg(6),vin=cfg(5);end
if t>=cfg(8),vin=cfg(7);end
y=[p;vin];
end
