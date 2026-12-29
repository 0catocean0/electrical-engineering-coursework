# Boost 独立双环仿真使用说明

本阶段验证 90～110 V 输入升压到 400 V 的独立 Boost 电路，提供平均模型和原生 Specialized Power Systems（SPS）开关模型。控制器采用电压外环 PID 的 PI 特例（`Kd=0`）与电感电流 PI 内环，包含软启动、积分抗饱和、占空比约束和锁存保护。全桥逆变器、LCL 与并网电流环尚未接入，本阶段不能证明整机功率因数、并网电流 THD 或整机效率达标。

## 运行入口

在 MATLAB 中将“当前文件夹”切换到本目录。

| 入口 | 用途 |
|---|---|
| `start_boost.m` | 一键执行 Boost 主测试和附加检查，完成后打开原生开关模型 |
| `run_boost_validation.m` | 执行两种模型的 14 项主测试，并写入运行状态文件 |
| `run_boost_tests('average')` | 运行平均模型的 7 项测试，返回汇总表 |
| `run_boost_tests('switching')` | 运行 SPS 开关模型的 7 项测试，返回汇总表 |
| `run_boost_tests('all')` | 依次运行两种模型，共 14 项；不传参数时也采用此模式 |
| `check_boost_details()` | 单独检查保护、周期平均、步长减半收敛及开关模型独立运行 |
| `run_boost_tests('replot')` | 根据已保存的数据重绘图表，不重新仿真 |
| `refresh_boost_results()` | 对既有记录统一整周期窗口后重算指标，不用于新参数验收 |

例如：

```matlab
summary = run_boost_tests('all');
checks = check_boost_details();
```

平均模型需要 MATLAB/Simulink；SPS 开关模型还需要 Simscape Electrical 中的 Specialized Power Systems。本项目面向 R2021b，不需要 STM32 开发板或硬件支持包。开关模型按 0.2 μs 步长计算，整套测试的运行时间取决于电脑性能。

`run_boost_validation.m` 将 `results_boost/validation_status.txt` 写为 `RUNNING`、`PASSED` 或 `FAILED`。其中状态对应 14 项主测试，附加检查需另看 `check_boost_details()` 的结果；中断后留下的 `RUNNING` 不能解释为通过。

## 两种模型与修改方式

| 模型 | 主要用途 |
|---|---|
| `boost_average_test.slx` | 连续能量状态与平均方程，用于快速分析双环动态和参数调整；不能生成真实开关纹波 |
| `boost_switching_test.slx` | MOSFET、二极管、电感、电容 ESR 与电阻负载组成的 SPS 电路，用于观察 PWM 和电流纹波 |

两个已保存模型都把算法源码嵌入 MATLAB Function 块，并把默认参数保存在模型工作区，可直接打开后点击“运行”，无需先往基础工作区加载参数。原生开关模型用受控电压源模拟输入端的 90～110 V 变化，400 V 母线由 Boost 电路及控制器动态建立。

修改 `init_params.m` 或 `boost_*.m` 后，需要重新执行 `build_boost_test('all')`，或运行会自动重建的测试入口，才能同步到 `.slx` 内部。重建会更新模型文件；若模型有未保存修改，脚本会停止，应先保存或另存手动版本。

主要源码：`boost_controller.m` 为双环控制器，`boost_pwm.m` 为 PWM 与快速保护，`boost_measurement_average.m` 为完整周期平均采样，`boost_average_rhs.m` 为平均电路方程，`boost_profile.m` 为输入/负载工况，`boost_extrema.m` 为全程快速峰值跟踪。

## 参数与启动口径

参数集中在 `init_params.m` 的 `p.boost` 中，主要设置如下：

| 项目 | 当前设置 |
|---|---|
| 母线目标 | 400 V |
| 电感 | 1 mH，串联电阻 0.08 Ω |
| 母线电容 | 1000 μF，ESR 0.05 Ω |
| MOSFET 导通电阻 | 0.03 Ω |
| 二极管模型 | 导通电阻 0.001 Ω，正向压降 0.8 V |
| PWM / 电流控制更新 | 50 kHz / 20 μs |
| 电压外环更新 | 1 ms |
| SPS 功率电路与门极计算步长 | 0.2 μs，每个 PWM 周期 100 点 |
| 平均模型积分 | 固定步长 `ode4`，20 μs |
| 软启动 | 0.60 s |
| 电流参考上限 / 快速过流门限 | 12 A / 14 A |
| 过压门限 / 占空比范围 | 430 V / 0～0.90 |

正常启动测试假定电容在仿真开始前已预充到当次输入电压，电感初始电流为 0 A。随后参考电压在 **0.6 s 内从该初始电压爬升到 400 V**。0.6 s 是软启动斜坡时长，不是预充电路的仿真时长；本阶段没有建立零电压电容的冷启动或实物预充过程。

开关模型向控制器提供已完成的上一 PWM 周期平均值，并加入一个 20 μs 周期的 PWM 更新延迟。快速过流/过压保护直接使用快速采样值关断门极，触发后保持锁存，直到从 `t=0` 重新运行复位；关断 MOSFET 后，电路仍可能经二极管导通。

## 工况与通过条件

两种模型各执行以下 7 项主测试。主测试已有一轮共 14 项实际通过记录；修改参数后仍应重新运行，并以本次输出为准。

| 工况 | 内容 |
|---|---|
| `nominal_100V` | 100 V 输入、700 W 额定电阻负载启动 |
| `input_90V` | 90 V 输入、700 W 额定电阻负载启动 |
| `input_110V` | 110 V 输入、700 W 额定电阻负载启动 |
| `input_steps` | 0.90 s：100→90 V；1.20 s：90→110 V |
| `load_350_to_700W` | 0.90 s 接入第二支路 |
| `load_700_to_350W` | 0.90 s 切除第二支路 |
| `overload_current_limit` | 90 V 输入下施加按 400 V 折算为 1400 W 的过载电阻，检查电流参考限幅功能 |

正常负载每支电阻为 `400^2/350 ≈ 457.14 Ω`。一支对应 400 V 时约 350 W，两支并联对应约 700 W。它们是**恒电阻负载**，实际功率随母线电压平方变化，并非恒功率源。过载测试使用更小的电阻；通过条件要求参考持续限幅为12 A、实际平均电流距12 A小于0.25 A、就绪标志为0且母线下降，**不能将其计作 400 V 正常稳压通过**。

当前正常工况调参目标包括：启动确认不晚于 0.85 s、扰动恢复不超过 0.25 s、末段母线位于 400±8 V、末端波形窗口纹波不超过 2 V 峰峰值，同时满足电流/电压、占空比与故障约束。确认与恢复均要求连续满足条件 0.04 s，并记录完整合格区间的结束时刻。这些是本阶段的工程验收设置。

直接打开模型时的默认组合工况为：从 100 V 预充状态启动；0.90 s 输入降至 90 V；1.25 s 输入升至 110 V；1.60 s 负载从 700 W 档切到 350 W 档，总时长 2 s。

## 结果和数值检查

所有输出均写入 `results_boost/`，重复运行会更新同名文件：

- `boost_metrics_<mode>.csv`、`boost_summary_<mode>.mat`：该模式的指标和汇总。
- `<model>_<case>.mat` 与同名 `.png`：各工况记录与动态波形。
- `boost_overview_<mode>.png`：该模式总览图。
- `validation_status.txt`：批量主测试状态。
- `step_convergence.mat`、`boost_additional_checks.mat`、`additional_checks.csv`：附加检查执行到相应步骤后生成的结果。
- `standalone_check/interactive_results.mat`：移除项目函数路径后，使用已保存开关模型运行默认组合工况的记录。
- `boost_control_model.png`、`boost_power_circuit.png`：附加检查完成后的模型及电路截图。

`boost_log` 按20 μs记录全程状态与控制量。全速波形仅捕获末尾约2 ms；随后 `boost_trim_cycles.m` 按整数PWM计数裁去不完整边缘，保留连续、从相位0到周期末点的整数周期，因此已保存窗口可能是99或100个周期。均值、纹波、功率及实际门极比例统一使用该窗口；没有补点或插值，也不是全程原始开关日志。全程电流最大绝对值、母线最大/最小值另以快速时基跟踪，峰值判断不只依赖尾部窗口。

`check_boost_details()` 比较0.2 μs与0.1 μs步长，检查保护锁存/复位、完整周期平均发布，并在隔离项目函数路径后运行保存模型。数值探针采用400 V电容和0 A电感电流，只用于步长比较，不属于正常启动测试。比较前必须确认母线、实际电流、约700 W输出、门极及故障状态正常，并对两组数据分别裁出完整周期。附加检查以实际生成结果为准。

稳压与恢复判据使用完整PWM周期平均母线电压。`FinalBusMean_V`、纹波及功率采用末端全速整周期窗口计算，`FinalDutyMean`是占空比命令均值，`ActualGateDuty`是实际门极高电平比例；离散PWM量化会使两者略有差别。

`ConductionModelEfficiency_percent` 是末端窗口内负载网络平均功率与输入平均功率之比。它反映当前简化导通损耗模型，负载网络功率还包含负载开关电阻损耗；未完整考虑器件开关损耗、磁芯损耗、驱动和控制电源等，也未包括后级逆变器，不能表述为整机效率或真实器件效率。平均模型还省略周期内纹波，不能替代开关模型检查。

如果发生 `BOOST:Acceptance`，先查看已保存的 CSV 和对应波形，区分正常稳压项与过载功能项。若发生编译或更早的仿真错误，本次结果可能未完整写出，不应把旧文件误当成本次结果。

## 官方资料

- [MathWorks R2021b：powergui 的离散求解、步长与初始状态设置](https://www.mathworks.com/help/releases/R2021b/physmod/sps/powersys/ref/powergui.html)
- [MathWorks R2021b：Series RLC Branch 与初始电感电流/电容电压](https://www.mathworks.com/help/releases/R2021b/physmod/sps/powersys/ref/seriesrlcbranch.html)
- [MathWorks R2021b：MOSFET 开关宏模型及其局限](https://www.mathworks.com/help/releases/R2021b/physmod/sps/powersys/ref/mosfet.html)
- [MathWorks R2021b：直流电路使用 Ideal Switch 的相关说明](https://www.mathworks.com/help/releases/R2021b/physmod/sps/powersys/ref/breaker.html)
- [MathWorks R2021b：模型工作区保存参数](https://www.mathworks.com/help/releases/R2021b/simulink/slref/simulink.modelworkspace.html)
