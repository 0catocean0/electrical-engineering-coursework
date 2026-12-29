# 02 · 基于 STM32F103 的多功能双时区数字电子钟

> 所属课程：《电子作品设计 / 动手集中实践》  
> 软硬件全栈开源项目：包含 **STM32F103C8T6 寄存器级 C11 固件 + 主机端单元测试 + 嘉立创 EDA 原理图与 PCB（Rev G / Rev H）+ Proteus 仿真 + OpenSCAD 3D 外壳 + 脱敏实拍图 + 课程报告与网页答辩 PPT**。

## 系统功能

- **四行同屏显示（0.96 寸 SSD1306 OLED）**：
  - 首行：当前公历日期与自动推算星期；
  - 第二行：北京时间（`BEI`）实时走时 `HH:MM:SS`；
  - 第三行：第二时区时间，支持 `TOK / UTC / NYC / HNL / DEL / DXB` 六个城市一键循环切换，自动计算跨日 `+1 / -1`；
  - 底行：DHT11 实时温湿度（固件自动兼容 DS18B20）与闹钟开关状态。
- **掉电保持与音乐闹钟**：
  - 通过 4 个功能键（设置 / 上调 / 下调 / 返回）+ 独立复位键完成年月日时分秒校准写入 `DS3231`；
  - 支持 3 首无源蜂鸣器 PWM 铃声（`CHIME / PULSE / STAR`）及 `15 / 30 / 60 s` 三档响铃时长，配置写入板载 `AT24C32` EEPROM 掉电不丢。
- **硬件迭代演进**：
  - **Rev G（100×100 mm）**：全直插双层教学底板，便于手工焊接与分模块排查；
  - **Rev H（84×80 mm）**：集成独立 Type-C + AMS1117-3.3 稳压供电模块与物理电源开关，立式紧凑布局（面积缩减 32.8%）。

## 引脚分配

| 接口 | 模块 | STM32 引脚 | 说明 |
| :--- | :--- | :--- | :--- |
| `J1` | 0.96" SSD1306 OLED | `PB6 (SCL)` / `PB7 (SDA)` | 软件 I²C，地址 `0x3C` |
| `J2` | DS3231 + AT24C32 | 共用 `PB6 / PB7` | RTC `0x68`，EEPROM `0x57` |
| `J3` | DHT11 温湿度模块 | `PA1` | 单总线，`4.7 kΩ` 上拉 |
| `J4` | 低电平无源蜂鸣器 | `PA6 (TIM3_CH1)` | PWM 驱动，高电平静音上拉 |
| `SW1–SW5` | 按键与复位 | `PB12 / PB13 / PB14 / PB15 / NRST` | 内部上拉，低电平触发 |

## 目录结构

```text
02-stm32-dual-zone-clock/
├── firmware/       # Keil5 工程 (STM32_Clock.uvprojx)、寄存器级 src/、主机单测 tests/、构建与对时脚本
├── hardware/       # 嘉立创 EDA Rev G/H 工程 (.epro2)、原理图/PCB PDF & PNG、BOM、焊接与装配指南
├── simulation/     # Proteus 8 仿真工程 (.pdsprj)、I2C 波形 CSV/PDF 与搭建指南
├── enclosure/      # OpenSCAD 开放式外壳模型 (.scad) 与尺寸图 PDF
├── photos/         # 脱敏版实物运行实拍图与 Keil5 编译烧录截图
└── report/         # 脱敏版课程报告 (.docx/.pdf)、完整源码文档、交互式网页答辩 PPT (defense-slides.html)
```

## 编译与测试

- **Keil MDK-ARM**：直接打开 `firmware/STM32_Clock.uvprojx` 编译烧录（`0 Error(s), 0 Warning(s)`）。
- **命令行构建 / 主机端单元测试**：参见 `firmware/build.ps1`、`firmware/test.ps1` 与 `firmware/sync_pc_time.ps1`。

## 视觉预览（已脱敏）

| Rev H 原理图 | Rev H 紧凑 PCB 预览 | 实物运行效果 |
| :---: | :---: | :---: |
| ![原理图](./hardware/Schematic_RevH_Modular_Preview.png) | ![PCB预览](./hardware/PCB_RevH_Compact_Preview.png) | ![实物运行](./photos/RevH_finished_board.jpg) |
