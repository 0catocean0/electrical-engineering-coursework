# 24 V → 16 V / 28 V 洞洞板直插双路直流变换器（LM2596 + LM2577 Rev C）

本方案采用低成本全直插器件在 `100 × 150 mm` 洞洞板上搭建双路独立 DC-DC 电路（共地、常通电，正极经先断后通单刀双掷开关切换至公共输出端），并完成多平台电路仿真与实物焊接测试。

## 关键参数

- **16 V 降压路（Buck）**：`LM2596T-ADJ`（150 kHz）+ `220 μH` 电感 + `SB560` 肖特基 + `470 μF/50 V` 滤波电解；实板万用表测通稳定输出 **16.0 V**。
- **28 V 升压路（Boost）**：`LM2577T-ADJ`（52 kHz）+ `220 μH` 电感 + `SB560` 肖特基 + 并联 `940 μF/50 V` 滤波电解；实板调试中因反馈/电容耐压故障发生爆电容现象，报告完整记录了故障机理与排查清单（注：按手册限流能力建议在 `≤ 1.5～1.8 A` 负载下测试）。

## 目录结构

```text
perfboard-lm2596-lm2577/
├── simulations/
│   ├── multisim-lm2596-lm2577/   # Multisim 14 交互手拨版（按空格切 16V/28V）与定时切换版
│   ├── multisim-sg3525/          # 备选 SG3525A 升降压切换工程与 Python 网表生成脚本
│   ├── matlab-simscape/          # MATLAB R2021b Simscape 开关模型与稳态波形
│   └── ltspice-and-python/       # LTspice 五脚芯片行为模型与 Python 数值核算脚本
├── hardware/
│   ├── bom/                      # Rev C 元器件 BOM 与采购核对清单
│   ├── perfboard-wiring/         # 洞洞板布局图、星形接地指南与逐点接线表
│   └── design-audits/            # 定型复核、接地与芯片电流能力核查报告
└── report/                       # 脱敏版 12 页扩充实验报告（.docx / .pdf）
```

> 注：65 MB 的 Multisim 原始二进制波形文件（`.gra`）已从仓库剔除，直接用 Multisim 14 打开 `.ms14` 按 `F5` 运行即可重新生成，仓库已保留高清波形截图与 CSV 数据。
