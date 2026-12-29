# 信号分析与处理 · 实验一～四全集

本目录包含《信号分析与处理》四次完整实验报告、仿真脚本、实测示波器波形与嵌入式数字滤波源码：

- **实验一**：非正弦周期信号的傅里叶级数分解与合成（[`reports/Exp1_Fourier_Series_Decomposition.pdf`](./reports/Exp1_Fourier_Series_Decomposition.pdf) + `figures/exp1-fourier/`）
- **实验二**：离散信号的谱分析（[`reports/Exp2_Discrete_Signal_Spectrum_Analysis.pdf`](./reports/Exp2_Discrete_Signal_Spectrum_Analysis.pdf) + [`exp2-matlab/exp2_run_all.m`](./exp2-matlab/exp2_run_all.m) + 10 张频谱/泄漏/分辨率对比图）
- **实验三**：抽样定理验证实验（[`reports/Exp3_Sampling_Theorem_Verification.pdf`](./reports/Exp3_Sampling_Theorem_Verification.pdf) + `figures/exp3-sampling/`）
- **实验四**：基于 STM32F4 的实时数字滤波（[`reports/Exp4_STM32_Digital_Filtering.pdf`](./reports/Exp4_STM32_Digital_Filtering.pdf) + `exp4-stm32-filter/` 一阶惯性滤波 `first-order-iir/` 与四点加权滤波 `four-point-fir/` 核心源码）

> 说明：`exp2-matlab/exp2_run_all.m` 已将输出路径修改为相对路径，在 MATLAB 中直接运行即可在 `exp2-matlab/figures/` 生成全部实验图表。STM32 工程已剔除标准外设库与编译产物，保留 `User/` 与 `BSP/` 核心驱动和滤波算法源码。
