function y = boost_extrema(t, current, voltage)
%BOOST_EXTREMA Fast-rate extrema so slow logs do not miss switching peaks.
%#codegen
persistent extrema
if isempty(extrema)
    extrema = zeros(3,1);
end
if t == 0
    extrema = [abs(current); voltage; voltage];
else
    extrema(1) = max(extrema(1), abs(current));
    extrema(2) = max(extrema(2), voltage);
    extrema(3) = min(extrema(3), voltage);
end
y = extrema;
end
