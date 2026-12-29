# 01 · 电力系统潮流计算求解器（PowerFlowpy）

> 所属课程：《电力系统稳态分析》课程设计  
> 核心特点：**仅使用 Python 标准库（零第三方依赖）**，完整实现大规模稀疏电力网络极坐标牛顿-拉夫逊潮流计算，并在 4 节点至 13,659 节点标准算例上对标 MATPOWER 验证通过。

## 核心特性

- **零依赖纯 Python 架构**：不依赖 NumPy / SciPy，拷贝至任意 Python 3.8+ 环境即可直接运行。
- **完备电网元件建模**：支持普通输电线路、接地并联导纳、非标准变比变压器及移相变压器（`src/network.py`）。
- **稀疏矩阵与 Tinney-2 优化**：内置 Tinney-2 最小度节点优化编号与列索引稀疏 LU 分解（`src/sparse_lu.py`），大幅抑制高维雅可比矩阵分解注入元。
- **全流程自动化**：一键完成 MATPOWER `.m` → 纯文本 `.txt` 转换、极坐标牛顿-拉夫逊迭代（收敛判据 `1e-8 p.u.`）、支路潮流与网损反算及标准报表输出。

## 目录结构

```text
01-power-flow-solver/
├── convert_data.py      # MATPOWER .m 算例 -> data/*.txt 格式转换脚本
├── main.py              # 潮流计算主入口（支持单算例或全算例批处理）
├── src/
│   ├── io_parser.py     # 算例解析、节点重编号与 PV/PQ/平衡节点分类
│   ├── network.py       # 稀疏节点导纳矩阵构造
│   ├── sparse_lu.py     # Tinney-2 最小度编号与列索引稀疏 LU 分解
│   ├── nr_solver.py     # 极坐标牛顿-拉夫逊迭代求解器
│   └── report.py        # 发电出力、支路潮流、网损反算与格式化报表
├── run case/            # 4 个原始 MATPOWER 算例 (.m)
├── data/                # 转换后的标准纯文本输入文件 (.txt)
├── results/             # 预生成的完整潮流计算结果报表
├── figures/             # 16 张高清图表（收敛曲线、稀疏结构、Tinney 加速比、MATPOWER 误差对比等）
└── report/              # 脱敏版课程设计报告（.docx / .pdf）
```

## 快速运行

```bash
cd 01-power-flow-solver

# 1. （可选）重新将 run case/*.m 转换为 data/*.txt
python convert_data.py

# 2. 一键求解全部 4 个标准算例（case4gs / case118 / case1888rte / case13659pegase）
python main.py

# 3. 单独求解指定算例
python main.py case4gs
python main.py case118
```

## 典型可视化预览

| 收敛特性曲线 | 稀疏结构与 Tinney-2 加速比 | MATPOWER 结果对比 |
| :---: | :---: | :---: |
| ![收敛曲线](./figures/fig1_convergence.png) | ![Tinney加速比](./figures/fig3_tinney_speedup.png) | ![MATPOWER对比](./figures/fig5_matpower_compare.png) |
