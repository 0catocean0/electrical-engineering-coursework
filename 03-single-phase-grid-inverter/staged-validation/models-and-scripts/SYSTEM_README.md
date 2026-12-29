# 两级单相并网逆变器整机仿真使用说明

## 工程内容

`grid_inverter_system.slx` 是 MATLAB R2021b 原生 Specialized Power Systems 整机模型，实际电气路径为 **90～110 V 直流输入→Boost→1000 μF 直流母线→全桥→LCL→理想电网**。两级共用同一个电气网络和一套 powergui。没有用测得母线驱动另一个理想电压源，没有保留 350/700 W 电阻负载，也没有第二只并联的母线电容。

全桥的 AC 返回为 B 桥臂中点，不能与 DC 负母线短接。并网开关在电网正线，PLL 在开关电网侧采样，因此隔离时仍能预锁相。SPS 元件采用简化开关与导通参数；本工程只做仿真，不需要 STM32 开发板或硬件支持包。

## 运行方法

解压后，在 MATLAB 将当前文件夹设为本目录。

| 入口 | 作用 |
|---|---|
| `start_system.m` | 重建整机、运行全部主工况及附加检查、生成图表、打开模型和示波器 |
| `build_grid_system()` | 仅重建、编译并保存原生 SLX |
| `run_system_tests()` | 运行 11 个整机主工况，保存 MAT 和 CSV |
| `check_system_logic()` | 单独核验启动匹配、故障锁存和轻载跳脉冲逻辑 |
| `check_system_details()` | 运行逻辑、健康步长比较、能量审计及隔离目录的保存模型测试 |
| `plot_system_results()` | 从既有真实运行记录绘图，不重复仿真 |

整套原生开关仿真可能运行十余分钟，取决于电脑性能。`start_system.m` 中断或报错后，应查看 `results_system/validation_status.txt`；只有完整验证成功时才为 `PASSED`，`RUNNING` 不能解释为已通过。

已保存 SLX 内含算法源码和默认模型工作区参数，可以直接打开并点击运行。修改 `.m` 算法或参数后，需要重新执行构建/验证入口才会同步到模型；若模型有未保存人工修改，重建入口会停止，应先保存或另存。

## 参数与时序

`system_params.m` 返回整机参数，复用 `init_params.m` 中 Boost 及 `inverter_params.m` 中后级参数，不改变前三阶段交付包。

| 项目 | 设置 |
|---|---|
| Boost | 1 mH、铜阻 0.08 Ω、50 kHz，电流采样 20 μs |
| 母线 | 目标 400 V，1000 μF，ESR 0.05 Ω |
| Boost 电压 PID | Kp=0.32、Ki=15.8、Kd=0 的 PI 特例，外环 1 ms |
| 全桥 | 20 kHz 单极性 SPWM，每桥臂 0.5 μs 死区，50 μs 控制采样 |
| LCL | L1=2 mH，L2=1 mH，各 0.1 Ω；Cf=4.7 μF 串联 Rd=4.7 Ω |
| PR | Kp=12，Kr=200，ωc=2π×5 rad/s，预畸变 Tustin |
| 功率步长 | 0.125 μs：Boost 每周期 160 点，全桥 400 点；比较步长 0.0625 μs |
| 全程状态 / 稳态快窗 | 50 μs / 1 μs |
| 参考功率斜率 | 700/0.15 W/s |

母线电容初始已预充至输入电压 90/100/110 V，电感初始电流 0；这不是 0 V 电容的冷启动或预充限流电路测试。隔离时桥 PWM 已从 t=0 工作，受低母线和调制上限限制逐渐建立交流侧电压，功率参考仍为 0。

监督器在最早 0.70 s 之后，要求实际周期平均母线为 380～415 V、PLL 内部锁定，且电网与滤波节点电压差的 20 ms 均方低通估计小于 15 V，以上连续满足 40 ms。随后在实测网压绝对值小于 6 V、瞬时压差小于 15 V 时发出合闸，实际开关再经过 50 μs 更新延迟；合闸后约 30 ms 才允许有功参考缓升。它验证的是预同步后在电网过零附近合闸，不是任意相位强制合闸。

## 本阶段新增控制

`system_boost_controller.m` 将原双环核心作为本地函数嵌入，增加明确的轻载跳脉冲：当外环电流参考小于 0.15 A，且母线已到达软启动参考附近（`Vbus>Vref-0.5V`），令占空比为 0。它解决后级尚未带载时 CCM 前馈持续泵能导致的过压；快速过流/过压保护仍独立工作。独立 Boost 阶段的源文件保持原逻辑。

后级继续使用并网侧 ig 的 PR 闭环、测得 PCC 电压的 SOGI-PLL、RL 电压前馈及参考极性死区补偿。i1 用于保护和状态记录；并网电流参考的幅值为 `sqrt(2)*P/Vrms`。PLL 与 PR 没有接入电网真相位或真频率，真值只在测试脚本评价误差。

## 验证范围与口径

11 工况覆盖额定、90 V、110 V、100→90→110 V、功率升降、电网 +5%、50→45/55 Hz、+10°相位及初相 90°启动。实际结果见 `SYSTEM_TEST_REPORT.md`、`results_system/system_metrics.csv` 和最终 Word 实验报告。

稳态快窗为最后 0.2 s，不含重复终点，50/45/55 Hz 分别为 10/9/11 周期。PF 使用 PCC 原始电压/电流的有向平均功率及真实 RMS；THD40 使用第 2～40 次谐波，宽带失真另包含记录带宽内间谐波与开关残余。1 μs 波形用于频谱，而输入/输出功率、界面功率及已知电阻损耗在每个 0.125 μs 功率步在线积分，避免用较慢波形采样估计开关功率。

末窗的电感/电容储能端点另外保留，检查 `Pin-Pgrid-ΔE/T`，并核对母线 ESR 和滤波器实际电阻损耗。效率为 `Pgrid/Pin` 的**当前导通损耗模型估算**；没有完整涵盖器件开关能量、反向恢复、磁芯、驱动、辅助电源及热损耗。

整机母线允许真实两倍工频能量脉动，未沿用独立 Boost 电阻负载阶段的 2 Vpp 限值。本阶段工程目标为母线均值 400±8 V、稳态纹波<8 Vpp、瞬时范围 380～415 V，以及功率误差<2%、PF>0.99、THD40和宽带残余<5%、模型效率>90%。动态恢复要求后向 20 ms 控制采样跟踪 RMSE<0.15 A、功率斜坡到目标、PLL误差<1°/0.1 Hz、周期平均母线偏差<8 V、并网且无故障，连续40 ms后确认，目标≤0.5 s。上述动态与母线容差是本阶段工程判据。

## 数据列与复核

每份 MAT 的 `r` 包含工况、共享参数模板、实际步长、指标、全程状态、稳态波形和能量端点。实际工况由 `r.scenario` 覆盖模板，生效功率步长由 `r.power_step_s` 指定，入口再据此派生电容初压、PWM时基和平均器点数；不能将模板中的100V初压、125ns步长或独立阶段保留的负载/400V源字段理解为所有工况的实际接线。整机未使用这些独立测试负载和理想母线源字段。`r.fast_time` 为严格 200000 点均匀窗口；重复终点不进 FFT，其能量信息保存在 `r.energy_endpoints`。

快窗 `r.fast_data` 共 35 列：

| 列 | 内容 |
|---|---|
| 1～10 | i1、ig、ic、vAB、vPCC、Vbus、iBoost、IbridgeDC、Idiode、LCL节点电压 |
| 11～18 | Vin、Boost门极、全桥A上/A下/B上/B下、延迟Boost占空比、延迟全桥调制度 |
| 19～24 | 总储能、实际并网开关、Boost故障、桥故障、直通标志、系统故障 |
| 25～32 | 从t=0累计的输入/并网/Boost输出/桥输入/桥输出能量、ESR损耗能量、Boost铜损能量、滤波电阻损耗能量 |
| 33～35 | Boost电感、母线电容、LCL的储能 |

全程 `r.data` 共 65 列：1～10同功率状态；11～12为功率指令/Vin；13～19为PLL七输出；20～26为PR七输出；27为延迟调制度；28～35为Boost八输出；36～38为Boost周期平均Vin/Vbus/iL；39～42为监督器四输出；43～48为全程电流/电压峰值和故障；49为总储能，50～52为分项储能，53～60为八项累计能量；61为延迟Boost占空比，62～64为Boost/桥/直通故障，65为实际并网开关。

## 原理与接口资料

- [MathWorks R2021b Universal Bridge](https://www.mathworks.com/help/releases/R2021b/physmod/sps/powersys/ref/universalbridge.html)
- [MathWorks R2021b Ideal Switch](https://www.mathworks.com/help/releases/R2021b/physmod/sps/powersys/ref/idealswitch.html)
- [MathWorks R2021b RLC初始状态](https://www.mathworks.com/help/releases/R2021b/physmod/sps/powersys/ref/seriesrlcbranch.html)
- [MathWorks Diode模型局限](https://www.mathworks.com/help/releases/R2021b/physmod/sps/powersys/ref/diode.html)
- [Imperix SOGI PLL](https://imperix.com/doc/implementation/sogi-pll)
- [Imperix PR控制器](https://imperix.com/doc/implementation/proportional-resonant-controller)
- [Imperix LCL滤波器阻尼](https://imperix.com/doc/implementation/active-damping-of-lcl-filters)
