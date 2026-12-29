model ServoFrictionCrawl
  "摩擦非线性随动电机位置误差控制系统 —— 低速爬行现象仿真模型"

  // ==================== 参数 ====================
  parameter Real Tem(unit="s") = 2 "机电时间常数 [0.5~10]";
  parameter Real Kd = 5 "传动系数 [2~10]";
  parameter Real k = 1.3 "增益 [1.1~1.5]";
  parameter Real F0(unit="N.m") = 2 "库仑摩擦力常数 [1~3]";
  parameter Real b(unit="N.m.s/rad") = 0.008 "黏性摩擦系数 [0.005~0.01]";
  parameter Real Fs(unit="N.m") = 2.5 "最大静摩擦力";
  parameter Real v(unit="rad/s") = 0.4 "参考跟踪速度";

  // ==================== 变量 ====================
  Real r(unit="rad") "参考位置 r(t)=v·t";
  Real e(unit="rad", start=0) "位置误差 e=r-θ";
  Real e_dot(unit="rad/s", start=0.4) "误差导数 ė=v-ω";
  Real u(unit="V") "控制电压 u=k·e";
  Real w(unit="rad/s", start=0) "电机角速度 ω";
  Real theta(unit="rad", start=0) "电机角位置 θ";
  Real Tf(unit="N.m") "摩擦转矩";
  Real Ta(unit="N.m") "施加转矩（摩擦前）";
  Real zeta "阻尼比 ζ";
  Real wn(unit="rad/s") "自然频率 ωn";
  Real e_sing_p(unit="rad") "w>0区奇点";
  Real e_sing_n(unit="rad") "w<0区奇点";

equation
  // 参考输入：匀速斜坡信号 r(t) = v·t
  r = v * time;

  // 位置误差及其导数
  e = r - theta;
  e_dot = der(e);

  // 比例控制律
  u = k * e;

  // 施加转矩 = 传动增益 × 控制电压
  Ta = Kd * u;

  // 摩擦非线性模型：静摩擦 + 库仑摩擦 + 黏性摩擦
  // |ω|>0 时：动摩擦 Tf = F0·sign(ω) + b·ω
  // ω≈0 时：静摩擦平衡外加转矩，超过Fs后脱出
  Tf = if abs(w) > 1e-6 then F0 * sign(w) + b * w 
       else if abs(Ta) <= Fs then Ta 
       else Fs * sign(Ta);

  // 电机一阶动态：Tem·dω/dt + ω = Ta - Tf
  Tem * der(w) + w = Ta - Tf;

  // 角位置 = 角速度积分
  der(theta) = w;

  // 分析用导出量
  // 阻尼比 ζ = 1/(2√(k·Kd·Tem))
  zeta = 1.0 / (2.0 * sqrt(k * Kd * Tem));
  // 自然频率 ωn = √(k·Kd/Tem)
  wn = sqrt(k * Kd / Tem);
  // w>0区奇点（由误差动力学方程得出）
  e_sing_p = (v + F0 + b * v) / (k * Kd);
  // w<0区奇点
  e_sing_n = (v - F0 + b * v) / (k * Kd);

  annotation(
    experiment(StartTime = 0, StopTime = 100, Tolerance = 1e-6, Interval = 0.01),
    Documentation(info = "<html>
<p>摩擦非线性随动电机位置误差控制系统仿真模型。</p>
<p><b>参数范围：</b></p>
<ul>
<li>Tem ∈ [0.5, 10] — 机电时间常数</li>
<li>Kd  ∈ [2, 10]   — 传动系数</li>
<li>k   ∈ [1.1, 1.5] — 增益</li>
<li>F0  ∈ [1, 3]    — 库仑摩擦力常数</li>
<li>b   ∈ [0.005, 0.01] — 黏性摩擦系数</li>
</ul>
<p><b>相平面分析：</b>切换线为 ė = v（即 ω = 0）。</p>
<p><b>低速爬行机理：</b>当 ζ 较小时，系统振荡幅度大，相轨迹反复穿越切换线，导致粘滑运动。</p>
<p><b>改善策略：</b></p>
<ol>
<li>增大 ζ（增大 k、Kd 或减小 Tem）→ 改变电机设计</li>
<li>减小 F0/Fs（加润滑）→ 改善已有电机</li>
</ol>
</html>"));
end ServoFrictionCrawl;