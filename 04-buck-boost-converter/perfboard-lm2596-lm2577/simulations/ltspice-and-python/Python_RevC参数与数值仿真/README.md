# 仿真文件说明

- run_numerical.py：实际运行的数值开关/切换模型，依赖 numpy、scipy、matplotlib。
- results/summary.json：完整结果、模型状态、ESR 扫描及数值核对。
- results/power_summary.csv：12 组功率级稳态结果。
- results/*nominal*.csv、*LCf_low*.csv：单周期波形（时间、输出端电压、电感电流）。重复时间戳表示开关边界两侧的 ESR 阶跃，不应删除后再测纹波。
- results/selector_*.csv：合闸后 1ms 的低压侧电容电压、负载电容电压和回灌电流。
- results/*.png：波形图。
- validation_plan.md：整体未完成的芯片及实测验证任务。

本次成功运行环境：<workspace>

```powershell
& '<workspace>' simulations/run_numerical.py
```

全部结果为简化模型结果，不是厂家芯片闭环仿真，不能作为 ±2% 精度、稳定性、保护、效率和温升的最终验收依据。每个稳态工况的占空比重新校准，平均电压不是独立验证结果。

## Rev B 共用规格与电阻负载

- run_revB.py：复用分段CCM求解器，模拟两路共用100μH、470μF/50V电解（Buck一只、Boost两只并联）的12个工况。
- results_revB/：共用规格结果及36个RC切换工况。RC为禁源100μs能量筛选，未含线路电感、接点弹跳或控制环路；不能作接点安全、芯片恢复或允许负载电容上限结论。
- reports/design_revB.md：统一规格、实验负载和采购未冻结项的完整说明。

运行：`python simulations/run_revB.py`（使用上方已验证具备依赖的Python环境）。
