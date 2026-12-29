within ;

model ServoFrictionCrawl_Diagram
  "摩擦非线性随动电机位置误差控制系统 —— 方框图"
  parameter Real Tem = 2.0 "机电时间常数";
  parameter Real Kd = 5.0 "传动系数";
  parameter Real k = 1.3 "比例增益";
  parameter Real F0 = 2.0 "库仑摩擦力常数";
  parameter Real b = 0.008 "黏性摩擦系数";
  parameter Real Fs = 2.5 "最大静摩擦力";
  parameter Real v = 0.4 "参考跟踪速度";

  Modelica.Blocks.Sources.Ramp ramp(height = v, duration = 100, offset = 0, startTime = 0) annotation(Placement(transformation(extent={{-154,16},{-134,36}})));
  Modelica.Blocks.Math.Feedback feedback annotation(Placement(transformation(extent={{-106,-10},{-86,10}})));
  Modelica.Blocks.Math.Gain gain_k(k = k) annotation(Placement(transformation(extent={{-58,-10},{-38,10}})));
  Modelica.Blocks.Math.Gain Kd_gain(k = Kd) annotation(Placement(transformation(extent={{-10,-10},{10,10}})));
  Modelica.Blocks.Math.Add torque_sum(k1 = +1, k2 = -1) annotation(Placement(transformation(extent={{38,-10},{58,10}})));
  Modelica.Blocks.Continuous.TransferFunction motor_tf(b = {1}, a = {Tem, 1}) annotation(Placement(transformation(extent={{86,-10},{106,10}})));
  Modelica.Blocks.Continuous.Integrator integrator_pos annotation(Placement(transformation(extent={{134,-62},{154,-42}})));
  FrictionBlock friction(F0 = F0, b = b, Fs = Fs) annotation(Placement(transformation(extent={{134,-10},{154,10}})));
  Modelica.Blocks.Sources.Constant const_v(k = v) annotation(Placement(transformation(extent={{-154,-36},{-134,-16}})));
  Modelica.Blocks.Math.Feedback e_dot_calc annotation(Placement(transformation(extent={{134,42},{154,62}})));

equation
  connect(ramp.y, feedback.u1) annotation(Line(points={{-134,26},{-120,26},{-120,0},{-106,0}}, color={0,0,127}));
  connect(feedback.y, gain_k.u) annotation(Line(points={{-86,0},{-58,0}}, color={0,0,127}));
  connect(gain_k.y, Kd_gain.u) annotation(Line(points={{-38,0},{-10,0}}, color={0,0,127}));
  connect(Kd_gain.y, torque_sum.u1) annotation(Line(points={{10,0},{38,0}}, color={0,0,127}));
  connect(torque_sum.y, motor_tf.u) annotation(Line(points={{58,0},{86,0}}, color={0,0,127}));
  connect(motor_tf.y, integrator_pos.u) annotation(Line(points={{106,0},{120,0},{120,-52},{134,-52}}, color={0,0,127}));
  connect(integrator_pos.y, feedback.u2) annotation(Line(points={{154,-52},{154,-92},{-106,-92},{-106,0}}, color={0,0,127}));
  connect(motor_tf.y, friction.w) annotation(Line(points={{106,0},{134,0}}, color={0,0,127}));
  connect(Kd_gain.y, friction.Ta) annotation(Line(points={{10,0},{134,0}}, color={0,0,127}));
  connect(friction.Tf, torque_sum.u2) annotation(Line(points={{154,0},{154,-92},{38,-92},{38,0}}, color={0,0,127}));
  connect(const_v.y, e_dot_calc.u1) annotation(Line(points={{-134,-26},{0,-26},{0,52},{134,52}}, color={0,0,127}));
  connect(motor_tf.y, e_dot_calc.u2) annotation(Line(points={{106,0},{120,0},{120,52},{134,52}}, color={0,0,127}));

  annotation(
    experiment(StartTime = 0, StopTime = 100, Tolerance = 1e-6, Interval = 0.01),
    Diagram(coordinateSystem(extent = {{-180, -120}, {180, 100}})),
    Icon(coordinateSystem(extent = {{-180, -120}, {180, 100}})),
    Documentation(info = "<html>
<p><b>摩擦非线性随动电机位置误差控制系统 —— 方框图</b></p>
<hr/>
<p><b>信号流主线：</b></p>
<pre>
  ramp → feedback → gain_k → Kd_gain → torque_sum → motor_tf → integrator_pos → 位置θ
    ↑                                                                      |
    └────────────────── 负反馈 ──────────────────────────────────────────────┘
</pre>
<p><b>摩擦回路：</b></p>
<pre>
  motor_tf.y(ω) → friction.w → friction(F0·sign(ω)+b·ω) → friction.Tf → torque_sum.u2(-)
  Kd_gain.y(Ta) → friction.Ta (用于静摩擦判断)
</pre>
<p><b>分析输出：</b></p>
<pre>
  e_dot_calc = const_v(v) - motor_tf.y(ω) = ė
</pre>
<hr/>
<p><b>参数范围：</b></p>
<ul>
<li>Tem ∈ [0.5, 10] — 机电时间常数</li>
<li>Kd  ∈ [2, 10]   — 传动系数</li>
<li>k   ∈ [1.1, 1.5] — 比例增益</li>
<li>F0  ∈ [1, 3]    — 库仑摩擦力常数</li>
<li>b   ∈ [0.005, 0.01] — 黏性摩擦系数</li>
</ul>
<p><b>切换线：</b> ė = v（即 ω = 0），将相平面分为两区。</p>
<p><b>低速爬行机理：</b> ζ = 1/(2√(k·Kd·Tem)) &lt; 1 时欠阻尼振荡，相轨迹反复穿越切换线 → 粘滑运动。</p>
<p><b>改善策略：</b></p>
<ol>
<li><b>增大 ζ</b>（增大 k、Kd 或减小 Tem）→ 抑制振荡幅度 → 需电机设计阶段考虑</li>
<li><b>减小摩擦</b>（加润滑降低 F0、Fs）→ 减小跟踪误差 → 适用于已有电机</li>
</ol>
</html>"));
end ServoFrictionCrawl_Diagram;
