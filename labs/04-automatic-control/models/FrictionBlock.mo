within ;

block FrictionBlock "摩擦非线性：静摩擦+库仑摩擦+黏性摩擦"
  parameter Real F0(unit="N.m") = 2.0 "库仑摩擦力常数";
  parameter Real b(unit="N.m.s/rad") = 0.008 "黏性摩擦系数";
  parameter Real Fs(unit="N.m") = 2.5 "最大静摩擦力";

  Modelica.Blocks.Interfaces.RealInput w "角速度";
  Modelica.Blocks.Interfaces.RealInput Ta "外加转矩";
  Modelica.Blocks.Interfaces.RealOutput Tf "摩擦转矩";

equation
  Tf = if abs(w) > 1e-6 then F0 * sign(w) + b * w
       else if abs(Ta) <= Fs then Ta
       else Fs * sign(Ta);

  annotation(
    Icon(graphics={
      Rectangle(extent={{-100,100},{100,-100}}, lineColor={0,0,0},
        fillColor={255,255,255}, fillPattern=FillPattern.Solid),
      Text(extent={{-80,40},{80,-40}}, textString="Friction",
        textStyle={TextStyle.Bold}),
      Text(extent={{-80,-50},{80,-80}}, textString="F0+b*w"),
      Line(points={{-100,0},{-60,0}}, color={0,0,127}),
      Line(points={{60,0},{100,0}}, color={0,0,127}),
      Line(points={{-100,80},{-60,80}}, color={0,0,127})
    }),
    Diagram);
end FrictionBlock;
