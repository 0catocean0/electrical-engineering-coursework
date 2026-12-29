# 电气工程及其自动化 · 课程设计与实验开源合集

> 本仓库整理并开源了电气工程及其自动化专业多个学期的核心课程设计、软硬件工程、仿真模型与实验报告，涵盖 **电力系统分析、电力电子技术、电机与拖动控制、嵌入式硬件开发（STM32 / 51）、信号分析与处理、电磁场有限元、自动控制原理与发电厂动力热力计算** 等方向。
>
> 所有代码、原理图、PCB、仿真工程、实物图片及报告文档均已完成**全面脱敏**（已去除姓名、学号、班级、院校、指导教师、本机路径、文档元数据及图片丝印/肖像等隐私信息），并剔除了编译缓存、超大二进制波形及第三方版权资料，开箱即用。

![Language](https://img.shields.io/badge/Python-3.8%2B-blue)
![Embedded](https://img.shields.io/badge/STM32-C11%20%2F%20Keil5-03234B)
![Simulation](https://img.shields.io/badge/MATLAB%20%2F%20Simulink-Multisim%20%2F%20LTspice-orange)
![EDA](https://img.shields.io/badge/EDA-EasyEDA%20Pro%20%2F%20Proteus-green)
![License](https://img.shields.io/badge/License-MIT-brightgreen)

---

## 一、核心课程设计（5 大工程）

| 编号 | 项目目录 | 所属课程 | 核心内容与技术栈 | 亮点指标 / 成果 |
| :---: | :--- | :--- | :--- | :--- |
| **01** | [`01-power-flow-solver`](./01-power-flow-solver) | 电力系统稳态分析 | **纯 Python 零第三方依赖**潮流计算求解器（牛顿-拉夫逊法 + Tinney-2 最小度编号 + 列索引稀疏 LU） | 跑通 `case4gs` 至 **13,659 节点** `case13659pegase`，对标 MATPOWER；附 16 张高清分析图与完整报告 |
| **02** | [`02-stm32-dual-zone-clock`](./02-stm32-dual-zone-clock) | 电子作品设计 / 动手集中实践 | STM32F103C8T6 双时区多功能数字电子钟（OLED + DS3231 + AT24C32 + DHT11 + 无源蜂鸣器） | **软硬件全栈开源**：嘉立创 EDA Rev G/H 原理图与 PCB、BOM、焊接指南、Proteus 仿真、OpenSCAD 外壳、寄存器级 C 固件与单测、网页答辩 PPT |
| **03** | [`03-single-phase-grid-inverter`](./03-single-phase-grid-inverter) | 电机学（综合实验四） | 700 W 两级式单相并网逆变器（Boost + 400 V 母线 + 单相全桥 + LCL + 自适应 SOGI-PLL + 准 PR + 死区补偿） | MATLAB/Simulink 一键运行自动弹 4 个中文示波器；实测 **698.26 W / PF 0.99974 / THD 1.53%**，附 4 阶段独立验证脚本 |
| **04** | [`04-buck-boost-converter`](./04-buck-boost-converter) | 电力电子技术 | 24 V 输入 → 16 V / 28 V 双路可切换直流变换器（**双方案合集**：LM2596/LM2577 洞洞板版 + TPS5450/TPS55340 双层 PCB 版） | 跨 **Multisim / SG3525 / Simscape / LTspice / Python** 多平台仿真，含 Gerber、BOM、洞洞板接地指南与真实爆电容排障复盘 |
| **05** | [`05-biomass-power-plant-thermo`](./05-biomass-power-plant-thermo) | 发电厂动力部分 | 生物质发电厂高温超高压中间再热动力系统（30 MW vs 40 MW）热力复算与方案论证 | 基于 Python + `iapws`（IAPWS-IF97）热平衡复算脚本、状态点 CSV、教材级 T–s 图绘制源码与论证报告 |

---

## 二、课程实验与专题报告（`labs/`）

详见 [`labs/README.md`](./labs/README.md)：

| 目录 | 课程 | 主要内容 |
| :--- | :--- | :--- |
| [`labs/01-signal-processing`](./labs/01-signal-processing) | 信号分析与处理 | 实验一～四完整报告（傅里叶级数、离散谱分析 MATLAB 脚本、抽样定理、STM32F4 一阶惯性/四点加权数字滤波源码） |
| [`labs/02-electromagnetic-fields`](./labs/02-electromagnetic-fields) | 电磁场 | Ansys Maxwell 二维静电场与二维恒定电场有限元仿真报告与工程文件 |
| [`labs/03-analog-electronics`](./labs/03-analog-electronics) | 模拟电子技术 | 实验六：100 / 500 / 1000 Hz RC 正弦波振荡器设计（Multisim `.ms14` 仿真 + 报告） |
| [`labs/04-automatic-control`](./labs/04-automatic-control) | 自动控制理论 | MWORKS / Modelica 仿真模型（二阶 RLC 阶跃响应、PjBL 摩擦非线性“低速爬行”系统）与数据表 |
| [`labs/05-stc89c52-pocket-calendar`](./labs/05-stc89c52-pocket-calendar) | 口袋开发板 PBL | 基于 STC89C52RC 的多功能万年历（原理图/PCB 工程文件 + PBL 报告） |
| [`labs/06-power-system-storage-paper`](./labs/06-power-system-storage-paper) | 电力系统稳态分析 | 课程论文：《新型电力系统背景下储能技术的稳态支撑机理与调度运行应用研究》 |
| [`labs/07-electric-machinery-winding`](./labs/07-electric-machinery-winding) | 电机学 | 实验一：鼠笼式异步电动机拆解、绕组绕制与试运行实验报告 |
| [`labs/08-engineering-internship`](./labs/08-engineering-internship) | 工程认识实习 | 电力电缆制造、农光互补光伏电站与垃圾焚烧环保发电厂实习技术报告 |

---

## 三、快速体验（无需专业 EDA 即可运行的部分）

```bash
# 1. 零依赖运行电力系统潮流计算（默认依次求解 4 / 118 / 1888 / 13659 节点算例）
python 01-power-flow-solver/main.py case4gs
python 01-power-flow-solver/main.py

# 2. 复现生物质发电厂 IF97 热力计算与 T-s 图绘制
pip install -r 05-biomass-power-plant-thermo/requirements.txt
python 05-biomass-power-plant-thermo/calculate_thermo.py
python 05-biomass-power-plant-thermo/plot_ts.py

# 3. 在浏览器中直接打开 STM32 双时区电子钟答辩网页幻灯片
# 打开 02-stm32-dual-zone-clock/report/defense-slides.html
```

---

## 四、目录结构总览

```text
electrical-engineering-coursework/
├── 01-power-flow-solver/             # 电力系统潮流计算（纯 Python）
├── 02-stm32-dual-zone-clock/         # STM32F103 双时区电子钟（固件 + PCB + Proteus + 外壳 + PPT）
├── 03-single-phase-grid-inverter/    # 700W 单相并网逆变器（Simulink + 4 阶段验证）
├── 04-buck-boost-converter/          # 24V→16V/28V 双路 DC-DC（洞洞板 Rev C + 双层 PCB 双方案）
├── 05-biomass-power-plant-thermo/    # 生物质发电厂 IF97 热力复算与 T-s 图
├── labs/                             # 8 门课程的实验报告、仿真工程与专题论文
├── docs/
│   └── SANITIZATION_CHECKLIST.md     # 隐私脱敏与开源合规检查记录
├── .gitignore
├── LICENSE
└── README.md
```

---

## 五、开源规范、脱敏与许可声明

1. **学术诚信提醒**：本仓库全部内容仅供**学习交流、算法复现与工程参考**，请勿直接照抄提交课程作业或实验报告。
2. **隐私与版权脱敏**：所有文档正文、页眉页脚、Office/PDF 属性元数据、工程路径、原理图标题栏、实物 PCB 丝印与实验照片均已脱敏清洗；未包含任何商业教材、历年试卷、指导书原件及第三方参考报告。详见 [`docs/SANITIZATION_CHECKLIST.md`](./docs/SANITIZATION_CHECKLIST.md)。
3. **开源协议**：
   - 源代码、脚本、仿真模型与硬件设计文件遵循 **[MIT License](./LICENSE)**。
   - 实验报告、文档与原创图表遵循 **CC BY-NC-SA 4.0**（署名-非商业性使用-相同方式共享）。
   - 第三方标准测试算例（如 MATPOWER 开源算例）及器件库模型版权归原权利人所有。
