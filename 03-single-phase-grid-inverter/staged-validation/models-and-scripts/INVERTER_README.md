# 单相全桥 SPWM、LCL 与并网 PR 电流环

本阶段用独立理想直流源给全桥供电，验证 400 V 母线、220 V/50 Hz 电网与最高 700 W 指令下的后级并网控制；另有母线降至 380 V 的工况。平均模型和原生 Specialized Power Systems（SPS）开关模型均包含 LCL、阻尼、电网测量、SOGI-PLL 与准 PR 电流环。当前尚未联接 Boost，结果不能作为前后级整机、完整效率或硬件实现的证明。

## 运行方式

在 MATLAB 中将“当前文件夹”切到本目录。使用 R2021b 的 MATLAB/Simulink；原生开关模型还需要 Simscape Electrical 中的 SPS。

| 入口 | 用途 |
|---|---|
| `start_inverter.m` | 完整流程入口：主测试、逻辑与附加检查、结果绘图及打开模型 |
| `run_inverter_tests('all')` | 重建两种模型，并分别运行 10 个工况，共 20 项主测试 |
| `run_inverter_tests('average')` | 运行平均模型的 10 个工况 |
| `run_inverter_tests('switching')` | 运行原生 SPS 开关模型的 10 个工况 |
| `check_inverter_logic()` | 检查门极死区、故障锁存/复位、控制器故障静音和指标计算 |
| `check_inverter_details()` | 附加数值收敛与独立运行等检查 |
| `plot_inverter_results()` | 从已保存的真实仿真记录绘图，不重新合成测试波形 |

例如：

```matlab
summary = run_inverter_tests('all');
logic_checks = check_inverter_logic();
detail_checks = check_inverter_details();
plot_inverter_results();
```

可以直接打开 `inverter_average_test.slx` 或 `inverter_switching_test.slx`，点击“运行”观察默认额定工况。两个模型均把源码嵌入 MATLAB Function 块，并把默认参数保存到模型工作区，不依赖先向基础工作区加载参数。

参数位于 `inverter_params.m`。修改参数或算法 `.m` 后，应执行 `build_inverter_test('all')` 或测试入口重新生成模型；外部源码不会自动替换 `.slx` 内嵌代码。重建前请保存或另存手动修改的模型，脚本会拒绝覆盖仍有未保存修改的同名模型。

## 电路、控制与参数

原生电路采用两桥臂 MOSFET/反并联二极管全桥。AC 输出是 A、B 中点之间的差分电压，B 是 AC 回线，不能与 DC 负母线短接。LCL 为 A→L1→电容节点→L2→电网，电容支路串联阻尼电阻后回到 B；电网回线也接 B。SPS 地仅给 DC 负母线提供参考。

电流误差使用**并网侧 `ig`**；逆变侧 `i1` 同时被真实测量并用于快速保护。LCL 电容分流使两者不同，图和报告应明确标注电流位置。当前方案直接闭环控制并网电流，不能称作逆变侧电流闭环。

PLL 只接收测得的 PCC 电压及复位，不接收电网真实相位/频率。准 PR 谐振中心使用上一控制周期的 PLL 估频，并采用预畸变 Tustin 差分实现。电流参考为：

```text
iref = sqrt(2) * P_slew / Vgrid_rms_estimated * sin(theta_PLL)
```

分母是 PLL 的电压有效值估计，不是瞬时电网电压。PR 输出与电网电压、低频 RL 模型前馈及死区补偿形成逆变电压指令，随后除以母线电压并限幅。调制指令经过一个 50 μs PWM 周期的更新延迟，再进入单极性 SPWM；四路顺序为 A上、A下、B上、B下。

死区补偿的符号依据由以下基波估计产生：

```text
i1_estimated = iref + Cf * omega_PLL * sqrt(2) * Vrms_PLL * cos(theta_PLL)
```

这是由电流参考与 PLL 估计电容电流组成的**纯前馈**，不是原始 `i1` 的反馈补偿或额外电流闭环。平均桥不包含死区电压损失，因此平均模型关闭该项补偿。

| 项目 | 当前参数 |
|---|---|
| L1 / L2 | 2 mH / 1 mH，各串联电阻 0.10 Ω |
| 滤波电容 / 串联阻尼 | 4.7 μF / 4.7 Ω |
| MOSFET 导通电阻 | 0.03 Ω |
| PR | `Kp=12 V/A`，`Kr=200 V/A`，谐振带宽参数 `wc=2π×5 rad/s` |
| PWM / 控制周期 | 20 kHz / 50 μs |
| 每桥臂死区 | 0.5 μs |
| SPS 功率步长 | 0.125 μs，每 PWM 周期 400 个基础步 |
| 末端波形记录周期 | 开关模型 1 μs；平均模型 5 μs |
| 平均模型积分 | 固定步长 `ode4`，5 μs |
| 调制度限幅 | ±0.95 |
| 快速保护门限 | `abs(i1)≥12 A` 或 `abs(ig)≥10 A` |

实际值以 `inverter_params.m` 和本次结果中保存的参数为准；步长是否足够应以实际收敛比较判定。开关保护使用延迟一个功率步的电流采样以打断代数环，触发后关断并锁存，重新从 `t=0` 运行才复位。

## 初始条件与测试工况

默认电网初相位为 0，从网压过零点开始，LCL 两侧电流与电容电压初值均为 0。模型从开始执行同步、PWM 和零有功电流控制；**0.25 s 起启动有功指令斜坡**，斜率为 `700/0.15 W/s`，从 0 到 700 W 需 0.15 s。该初态不验证任意电网相位合闸、初始电压不匹配时的浪涌或实物接触器并网过程。

两模型各包含以下 10 个工况；未列出的动态事件默认不发生，所有动态事件在 0.6 s 施加：

| 工况 | 内容 |
|---|---|
| `nominal` | 400 V DC、220 V/50 Hz 电网、700 W 指令 |
| `power_up` | 350→700 W 指令 |
| `power_down` | 700→350 W 指令 |
| `grid_plus5pct` | 电网有效值 220→231 V |
| `frequency_45` | 电网 50→45 Hz，频率变化保持相位连续 |
| `frequency_55` | 电网 50→55 Hz，频率变化保持相位连续 |
| `phase_plus10deg` | 电网相位增加 10° |
| `bus_380V` | 独立理想直流源 400→380 V |
| `grid_200V` | 200 V 有效值电网稳态 |
| `grid_240V` | 240 V 有效值电网稳态 |

电网真值只用于外部评价 PLL 误差；没有送入控制器代替估计结果。

## 指标口径与恢复判定

稳态指标使用末尾 **0.2 s** 的均匀采样窗口，去掉重复终点。这分别包含 50 Hz 的 10 周期、45 Hz 的 9 周期、55 Hz 的 11 周期，不在启动或扰动瞬间计算稳态 FFT。

- 有功功率为 `mean(vPCC.*ig)`，电流方向取逆变器注入电网为正。真实 PF 为有向有功功率除以电压和电流 RMS 的乘积；不能取绝对值掩盖功率方向。
- `DisplacementPF` 只反映基波相位差，作为辅助结果，不能代替包含畸变影响的 `TruePF`。
- `THD40_percent` 去除 DC，按第 2～40 次谐波 RMS 平方和的平方根除以基波 RMS；FFT 系数转换为 RMS 后列出各次幅值。
- `BroadbandDistortion_percent` 从总电流 RMS 中去除 DC 和基波，保留间谐波、开关残差及其他已记录的非基波分量。它与仅统计 2～40 次谐波的 THD 不相同，带宽也受记录采样率限制。
- DC 电流单列为 `DCcurrent_A`。传感器位置、采样周期、稳态窗口和频带应随指标一并说明。

主测试对正常稳态采用功率相对误差小于 2%、`TruePF>0.99`、THD40 与宽带残余均小于 5%，以及 PLL、峰值电流、调制度、故障和无直通条件。这些是本阶段脚本的判定设置；完整结果需由本次运行生成，不能从控制器结构推定已通过。

动态恢复同时要求：按 50 μs 控制采样计算的**后向 20 ms 电流跟踪 RMSE 小于 0.15 A**、功率斜坡到达目标（差小于 1 W）、PLL 相位误差小于 1°、频率误差小于 0.1 Hz，且无故障。上述条件连续满足 40 ms 后才确认恢复，记录该完整合格区间的结束时刻相对事件的延迟；限值为 0.35 s。这是本阶段工程定义，不代表教师规定了相同的恢复时间阈值。

## 输出与复现

结果位于 `results_inverter/`：

- `inverter_metrics_<mode>.csv`：所选模式的各项指标和 `Pass`。
- `<model>_<case>.mat`：每个工况的 `r` 结构，包含参数、工况、控制周期日志、稳态波形、误差和指标。
- `plot_inverter_results()` 从以上记录生成额定波形/FFT、SPWM、动态工况和指标对比的 PNG/PDF 图。
- `check_inverter_logic()` 和 `check_inverter_details()` 返回检查结构；附加检查的实际状态及数值以对应入口本次运行结果为准。

`inverter_log` 按 50 μs 保存全程控制状态；`inverter_fast_log` 保存末尾 0.2 s 波形。全程 `i1`、`ig` 的最大绝对值及故障/直通历史由 `Fast_extrema` 按功率求解步长跟踪，不仅从末端窗口取峰值。1 μs 门极图不能精确分辨 0.5 μs 死区，应以逐功率步的逻辑检查验证非重叠和关断间隔。

运行入口会重建并更新同名输出。若中断、报错或参数更改后未复跑，不应把旧 CSV、MAT 或图片当作当前结果。SPS 器件采用简化开关/导通电阻模型，未覆盖完整器件开关损耗、驱动、热特性和前级损耗，不能据此宣称整机效率或硬件性能达标。

## 官方资料

- [MathWorks R2021b：Universal Bridge 的单相两桥臂及门极顺序](https://www.mathworks.com/help/releases/R2021b/physmod/sps/powersys/ref/universalbridge.html)
- [MathWorks R2021b：单极性 SPWM 与双桥臂调制](https://www.mathworks.com/help/releases/R2021b/physmod/sps/powersys/ref/pwmgenerator2level.html)
- [Imperix TN110：准 PR、离散差分与 PLL 估频更新](https://imperix.com/doc/implementation/proportional-resonant-controller)
- [MathWorks：Tustin 及频率预畸变](https://www.mathworks.com/help/control/ug/continuous-discrete-conversion-methods.html)
- [Imperix TN123：LCL 共振、阻尼与数字控制延迟](https://imperix.com/doc/implementation/active-damping-of-lcl-filters)
- [MathWorks：真实功率因数定义](https://www.mathworks.com/help/mcb/ref/totalpowerfactor.html)（此现成模块从 R2026b 才提供；本项目在 R2021b 中自行按定义计算。）
- [MathWorks：`thd` 的 dBc 单位与谐波阶次设置](https://www.mathworks.com/help/signal/ref/thd.html)（本项目使用明确阶次的自编 FFT 指标，不直接拿 dBc 与 5% 比较。）
