# 自动控制理论 · MWORKS / Modelica 仿真模型

收录《自动控制理论》实验及研究型学习（PjBL）阶段基于 **Modelica / MWORKS Sysplorer** 自主编写的仿真模型、框图与数值计算表：

- `models/SecondOrderRLC.mo`：典型二阶 RLC 电路欠阻尼/临界阻尼/过阻尼阶跃响应模型（配 `data/second_order_calculation_table.csv`、`data/typical_elements_step_data.csv` 与 `figures/SecondOrderRLC_diagram.png`）。
- `models/ServoFrictionCrawl.mo`、`models/ServoFrictionCrawl_Diagram.mo`、`models/FrictionBlock.mo`：PjBL 课题——含静摩擦/库仑摩擦/黏性摩擦非线性环节的随动电机位置误差控制系统“低速爬行”现象建模与仿真（配 `figures/ServoFrictionCrawl_Diagram.png`）。
- `models/zikongshiyan1_package.mo`：典型环节实验 Modelica 包定义。
