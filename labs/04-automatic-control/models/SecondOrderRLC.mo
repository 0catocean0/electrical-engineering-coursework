model SecondOrderRLC
  import Modelica.Electrical.Analog.Basic;
  import Modelica.Electrical.Analog.Sources;
  import Modelica.Electrical.Analog.Sensors;

  parameter Real R(unit = "Ohm") = 10 "电阻";
  parameter Real L(unit = "H") = 0.1 "电感";
  parameter Real C(unit = "F") = 0.001 "电容";
  parameter Real V_step(unit = "V") = 5 "阶跃电压幅值";
  final parameter Real omega_n(unit = "rad/s") = 1 / sqrt(L * C) "自然频率";
  final parameter Real zeta(unit = "1") = R / 2 * sqrt(C / L) "阻尼比";

  Sources.StepVoltage Vs(V = V_step, startTime = 0.01) annotation(Placement(visible = true, transformation(origin = {-60, 20}, extent = {{-10, -10}, {10, 10}}, rotation = -90)));
  Basic.Ground G annotation(Placement(visible = true, transformation(origin = {-60, -20}, extent = {{-10, -10}, {10, 10}})));
  Basic.Resistor R1(R = R) annotation(Placement(visible = true, transformation(origin = {-10, 20}, extent = {{-10, -10}, {10, 10}})));
  Basic.Inductor L1(L = L) annotation(Placement(visible = true, transformation(origin = {30, 20}, extent = {{-10, -10}, {10, 10}})));
  Basic.Capacitor C1(C = C) annotation(Placement(visible = true, transformation(origin = {70, 20}, extent = {{-10, -10}, {10, 10}})));

  Sensors.VoltageSensor vR annotation(Placement(visible = true, transformation(origin = {-10, -10}, extent = {{-10, -10}, {10, 10}})));
  Sensors.VoltageSensor vL annotation(Placement(visible = true, transformation(origin = {30, -10}, extent = {{-10, -10}, {10, 10}})));
  Sensors.VoltageSensor vC annotation(Placement(visible = true, transformation(origin = {70, -10}, extent = {{-10, -10}, {10, 10}})));

equation
  connect(Vs.p, R1.p);
  connect(R1.n, L1.p);
  connect(L1.n, C1.p);
  connect(C1.n, Vs.n);
  connect(Vs.n, G.p);
  connect(vR.p, R1.p);
  connect(vR.n, R1.n);
  connect(vL.p, L1.p);
  connect(vL.n, L1.n);
  connect(vC.p, C1.p);
  connect(vC.n, C1.n);

  annotation(
    experiment(StartTime = 0, StopTime = 0.2, Tolerance = 1e-6, Interval = 0.0002),
    Diagram(coordinateSystem(extent = {{-100, -60}, {100, 60}})));
end SecondOrderRLC;