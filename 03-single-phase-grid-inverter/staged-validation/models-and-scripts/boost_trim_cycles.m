function [t,x] = boost_trim_cycles(t,x,fsw,step,stop_s)
%BOOST_TRIM_CYCLES Contiguous phase-zero-aligned complete PWM cycles.
% Uses the same integer tick convention as boost_pwm. Floating-point enable
% boundaries may miss phase zero; partial periods are discarded, not filled.
t=t(:);
assert(size(x,1)==numel(t),'BOOST:CycleWindowShape','Time/data size mismatch.');
points=round(1/(fsw*step));
assert(points>=1 && abs(points*fsw*step-1)<1e-8, ...
    'BOOST:CycleGrid','Step must divide the PWM period.');
ticks=round(t/step);
keep=ticks<round(stop_s/step);
t=t(keep);x=x(keep,:);ticks=ticks(keep);
first=find(mod(ticks,points)==0,1,'first');
assert(~isempty(first),'BOOST:CycleWindowEmpty','No PWM cycle boundary.');
count=floor((numel(t)-first+1)/points)*points;
assert(count>=points,'BOOST:CycleWindowShort','No complete PWM period.');
index=first:first+count-1;
t=t(index);x=x(index,:);ticks=ticks(index);
assert(all(diff(ticks)==1) && mod(ticks(1),points)==0 && ...
    mod(ticks(end)+1,points)==0 && mod(numel(t),points)==0, ...
    'BOOST:CycleWindowGrid','Missing ticks or partial PWM cycles.');
end
