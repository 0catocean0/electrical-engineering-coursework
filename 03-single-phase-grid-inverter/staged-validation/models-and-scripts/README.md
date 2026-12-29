# 单相并网逆变器：参数初始化与 SOGI-PLL 独立测试

本阶段提供共用参数、离散 SOGI-PLL 源码、Simulink 建模脚本和独立测试入口，面向 MATLAB/Simulink R2021b。当前模型属于信号级 PLL 测试，尚未包含 Boost、全桥逆变器、LCL 和并网电流环，不能据此认定整机功率因数、并网电流 THD 或效率达标。

## 开始使用

在 MATLAB 中将“当前文件夹”切换到本目录，打开 `start_here.m` 并点击运行，也可以在命令窗口输入：

```matlab
summary = run_pll_tests();
```

`start_here.m` 调用同一组测试；测试函数正常返回后，显示汇总表，运行模型默认连续扰动工况，再打开 `pll_test` 模型及相位误差示波器。本阶段不需要实物、STM32 支持包或 Simscape 功率电路模块。

若只想生成并观察默认交互工况，可执行：

```matlab
build_pll_test();
open_system('pll_test');
```

随后点击模型中的“运行”。已经生成的 `pll_test.slx` 也可以直接打开运行。重建前请保存或关闭有未保存修改的 `pll_test`；建模脚本会检测这种情况并停止，避免丢失手动修改。

## 文件与参数

| 文件 | 作用 |
|---|---|
| `start_here.m` | 运行测试并打开模型的入口 |
| `init_params.m` | 返回参数结构体 `p`，不修改基础工作区 |
| `sogi_pll.m` | 每个采样周期执行一次的 PLL 算法，含状态、频率限幅和内部锁定标志 |
| `grid_signal.m` | 生成可调电网电压，以及供测试仪表使用的真实相位、频率和有效值 |
| `build_pll_test.m` | 生成 `pll_test.slx`，保存默认参数并嵌入算法源码 |
| `run_pll_tests.m` | 逐项仿真、计算指标、导出数据和图片，并按调参目标判定 |
| `run_stage1_validation.m` | 批处理验证入口，额外写出完成或报错状态 |
| `validate_standalone_model.m` | 移除源码路径后运行保存模型，检查自包含性和默认连续扰动 |
| `PLL_TEST_REPORT.md` | 本次真实测试的结果、口径和当前边界 |

`p.ratings` 保存课设额定值和指标；`p.timing` 保存初选开关频率与 PLL 采样周期；`p.pll` 保存算法增益、频率范围等设置；`p.test` 保存测试工况和判定阈值。当前 PLL 采样周期为 **50 μs**。Boost 50 kHz、全桥 20 kHz 及功率电路初选步长只是后续设计的起点，电感、母线电容和 LCL 参数尚未设计完成。

模型采用离散固定步长，`Ts_pll`、`pll_cfg` 和 `grid_cfg` 保存在模型工作区；MATLAB Function 块中嵌入了源码。因此运行已生成模型无需先向基础工作区加载参数。修改本目录的 `.m` 源码或 `init_params.m` 后，应重新执行 `build_pll_test()` 或 `run_pll_tests()`，将变更写入模型；单独修改 `.m` 不会自动改变 `.slx` 内已嵌入的代码。

## 默认交互工况

直接运行模型时，初始电压为 220 V 有效值、频率为 50 Hz、初相位为 30°，总时长为 2 s。三个扰动依次发生：

| 时刻 | 变化 |
|---|---|
| 0.5 s | 频率从 50 Hz 变为 51 Hz，保持相位连续 |
| 1.0 s | 相位增加 10° |
| 1.5 s | 电压有效值从 220 V 变为 231 V，即增加 5% |

`Voltage_scope` 对比输入电压与 PLL 重构电压；`Frequency_scope` 对比真实频率与估计频率；`Phase_error_scope` 显示包裹到 ±180° 的相位误差；`Internal_lock_scope` 显示算法内部锁定标志。

PLL 采用正弦约定 `v_grid = V_peak * sin(theta_grid)`。输出的 `theta_hat` 与**当前输入采样时刻**对齐，随后才存储下一采样时刻的预测相位；计算相位误差时不要再人为平移一个采样点。真实相位、频率仅进入测试记录和比较支路，PLL 估计器只接收采样电压、复位和配置参数。

## 八种独立测试

`run_pll_tests()` 将每种工况单独运行 1.4 s，均从 30° 初始电网相位和复位状态开始。除稳态工况外，单项扰动发生在 0.5 s。

| 测试名 | 工况 |
|---|---|
| `steady_50Hz` | 220 V、50 Hz 稳态及启动锁定 |
| `frequency_49Hz` | 50 Hz → 49 Hz |
| `frequency_51Hz` | 50 Hz → 51 Hz |
| `phase_plus_10deg` | 相位增加 10° |
| `phase_minus_10deg` | 相位减小 10° |
| `voltage_plus_5pct` | 220 V → 231 V |
| `frequency_45Hz` | 50 Hz → 45 Hz |
| `frequency_55Hz` | 50 Hz → 55 Hz |

频率阶跃测试保持相位连续，与相位阶跃测试分开。八种单项测试和默认模型中的连续三次扰动是两种不同的观察方式。

当前调参目标为：相位误差不超过 1°、频率误差不超过 0.1 Hz、电压有效值估计误差不超过 1%，并连续满足 0.04 s；启动与扰动后的恢复时间目标均为 0.30 s，末尾 0.20 s 也须持续满足误差条件，估计频率应保持在 40～60 Hz。锁定/恢复时间记录的是首个完整合格区间的**结束时刻**。这些是本阶段设定的工程调参目标，不是课设文件另行规定的硬指标。实际结果见测试报告和 results/ 数据。

`internal_lock_flag` 依据 PLL 内部的电压幅值、归一化鉴相量和同相分量判定；它无法代替与外部真实相位、频率的比较。测试表中的 `Pass` 由独立误差和时间条件计算，不能仅凭内部标志为 1 判断通过。

## 查看输出与处理未通过工况

测试入口将结果写入本目录下的 `results/`：

- `pll_metrics.csv`：每种工况的启动/恢复时间、末段误差、估计均值及判定结果。
- `pll_test_results.mat`：参数、工况、原始采样记录、误差和汇总表。
- 各工况同名 `.png` 与 `pll_overview.png`：波形及误差图。
- `test_summary.txt`：本次运行环境、调参目标和指标摘要。

重复运行会更新同名输出。最终判定以本次实际生成的表格、数据和波形为准。已完成的本次测试结果见 `PLL_TEST_REPORT.md`。

若某项未达到目标，测试函数在保存汇总后会抛出 `PLL:Acceptance` 错误；可先检查 `pll_metrics.csv` 和对应波形，再调整 `init_params.m` 中的 PLL 参数并重新运行。`start_here.m` 此时会在断言处停止，模型不会自动跳到最后的打开步骤。若出现编译、信号尺寸或其他更早的错误，当次结果可能尚未完整生成，应先根据 MATLAB 报错定位。

## 官方资料

- [Imperix TN104：SOGI PLL 的结构、离散实现及动态响应权衡](https://imperix.com/doc/implementation/sogi-pll)
- [MathWorks R2021b：Stateflow.EMChart，用于设置 MATLAB Function 源码与离散采样周期](https://www.mathworks.com/help/releases/R2021b/simulink/slref/stateflow.emchart.html)
- [MathWorks R2021b：模型工作区与随模型保存参数](https://www.mathworks.com/help/releases/R2021b/simulink/slref/simulink.modelworkspace.html)
- [MathWorks R2021b：To Workspace 的 Timeseries 数据记录](https://www.mathworks.com/help/releases/R2021b/simulink/slref/toworkspace.html)
- [MathWorks R2021b：persistent 变量初始化规则](https://www.mathworks.com/help/releases/R2021b/simulink/ug/initialize-persistent-variables.html)
