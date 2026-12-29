# 05 · 生物质发电厂高温超高压中间再热动力系统热力复算与论证

> 所属课程：《发电厂动力部分》课程设计  
> 核心内容：针对生物质发电厂传统高温高压 30 MW（非再热）与高温超高压 40 MW（一次中间再热）两套动力系统方案，基于 **IAPWS-IF97** 水蒸气物性标准编写独立 Python 热平衡复算脚本、绘制教材级 T–s 循环图并完成可行性论证。

## 目录结构

```text
05-biomass-power-plant-thermo/
├── calculate_thermo.py   # IF97 水蒸气物性核验、状态点计算与热平衡复算脚本
├── plot_ts.py            # 30 MW / 40 MW 主循环 T–s 图绘制脚本
├── requirements.txt      # 依赖清单（iapws / numpy / matplotlib 等）
├── data/
│   ├── state_points.csv       # 给定工况与理想化模型关键状态点表
│   └── thermo_results.json    # 完整数值与模型边界条件汇总
├── figures/              # 生成的高清 T–s 图（PNG / PDF / SVG）
├── notes/                # 计算边界说明、图表注释、来源校核与论证底稿
└── report/               # 脱敏版课程设计报告（.docx / .pdf）
```

## 快速复现

```bash
cd 05-biomass-power-plant-thermo
pip install -r requirements.txt
python calculate_thermo.py
python plot_ts.py
```

## 循环图预览

| 30 MW 非再热主循环 T–s 图 | 40 MW 中间再热主循环 T–s 图 |
| :---: | :---: |
| ![30MW T-s](./figures/ts_30mw.png) | ![40MW T-s](./figures/ts_40mw.png) |
