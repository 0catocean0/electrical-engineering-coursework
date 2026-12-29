# STM32 双时区电子钟 — Proteus 8.17 实操仿真搭建指南

本目录已准备好**专为 Proteus 8.17 编译并经 PROSPICE 实测通过的仿真固件**：
- 仿真固件：`RevH_Proteus_Sim.hex`（基于 `STM32程序\src` + `Proteus版_board.c` 独立编译，未改动你的实物板源码）
- 对照参考图：`Proteus_RevH_搭建参考图.png`

> **为什么不直接用旧的 `STM32_Dual_Clock_RevG_导线原理图.pdsprj`？**
> 旧 `.pdsprj` 是脚本自动生成的占位灰框（不含 Proteus 8.17 的 `LCDPIXEL.DLL` / `DHTXX.DLL` / `ACTIVE.LIB` 动态交互模型，也未绑定 `.hex`），所以打开后杂乱且无法动态点亮屏幕。在 Proteus 8.17 里直接从官方库按 `P` 放入下面 11 种真模型，3 分钟即可搭出和参考图一样整洁、可实时按键交互的仿真！

---

## 一、按 `P`（Pick Devices）搜库器件清单（已核对 Proteus 8.17 实有库）

| 序号 | 位号 | Proteus 搜索关键词 | 所属库 | 关键参数 / 说明 |
| :---: | :---: | :--- | :--- | :--- |
| 1 | `U1` | **`STM32F103C8`** | `CM3_STM32.LIB` | 双击加载 `RevH_Proteus_Sim.hex`，频率设 **`8MHz`** |
| 2 | `U2` | **`OLED12864I2C`** | `DISPLAY.LIB` | 真 SSD1306 图形屏（I²C 地址 `0x78`），可实时点亮显示 |
| 3 | `U3` | **`DHT11`** | `TRXD.LIB` | 带温湿度微调按钮，仿真时可实时点 `+`/`-` 改温湿度 |
| 4 | `U4` | **`DS1307`** | `MAXIM.LIB` | I²C 实时时钟（地址 `0x68`）；**`VCC`/`GND` 为隐藏引脚**。不放 `U4` 固件也会自动启用软时钟照常走时 |
| 5 | `Q1` | **`2N3906`** | `BIPOLAR.LIB` | PNP 三极管，低电平导通（与实物低电平蜂鸣器模块一致） |
| 6 | `BUZ1` | **`SOUNDER`** | `ACTIVE.LIB` | 无源 PWM 发声器件（切勿选 `BUZZER`，固件输出的是 PWM 音调） |
| 7 | `SW1~SW5` | **`BUTTON`** | `ACTIVE.LIB` | 交互按键（`设置` / `上调` / `下调` / `返回` + `复位`） |
| 8 | `R1~R6` | **`RES`** | `DEVICE.LIB` | `R1/R2/R3 = 4.7k`，`R4 = 1k`，`R5/R6 = 10k` |
| 9 | `C1` | **`CAP`** | `DEVICE.LIB` | `100nF`（复位滤波电容） |
| 10 | `X1` | **`CRYSTAL`** | `DEVICE.LIB` | 设频率 **`32.768kHz`**（接 `DS1307` 的 `X1`/`X2`） |
| 11 | `B1` | **`BATTERY`** | `ACTIVE.LIB` | 设电压 **`3V`**（接 `DS1307` 的 `VBAT` 到地） |

> 电源与接地符号：点左侧工具栏 **Terminals Mode（两个箭头图标）**，分别选 **`POWER`**（接 `+3.3V`）和 **`GROUND`**（接 `GND`）。

---

## 二、零交叉连线对照表（完全对应 Proteus 符号左右侧引脚）

### 左侧引脚（连接复位、DHT11、蜂鸣器）
| STM32F103C8 引脚 | 连接目标 | 备注 |
| :--- | :--- | :--- |
| `NRST (7)` | `R5 (10k)` 上拉到 `POWER`；`C1 (100nF)` 到 `GROUND`；`SW5 (复位)` 到 `GROUND` | 标准 RC 上电复位 |
| `VBAT (1)` | `POWER (+3.3V)` | 备份电源 |
| `BOOT0 (44)` | `GROUND` | 从主 Flash 启动 |
| `PA1 (11)` | `U3 (DHT11)` 的 `DATA` + `R3 (4.7k)` 上拉到 `POWER` | `DHT11` 的 `VDD` 接 `POWER`，`GND` 接 `GROUND` |
| `PA6 (16)` | `R4 (1k)` -> `Q1 (2N3906)` 基极 `B`（同时 `B` 经 `R6 10k` 上拉到 `POWER`） | `Q1` 发射极 `E` 接 `POWER`，集电极 `C` -> `BUZ1 (SOUNDER)` -> `GROUND` |

### 右侧引脚（连接 OLED、DS1307、4 个功能按键）
| STM32F103C8 引脚 | 连接目标 | 备注 |
| :--- | :--- | :--- |
| `PB6 (42)` | `U2 (OLED12864I2C)` 的 `SCL` + `U4 (DS1307)` 的 `SCL (6)` + `R1 (4.7k)` 上拉到 `POWER` | I²C 时钟总线 |
| `PB7 (43)` | `U2 (OLED12864I2C)` 的 `SDA` + `U4 (DS1307)` 的 `SDA (5)` + `R2 (4.7k)` 上拉到 `POWER` | I²C 数据总线；`OLED` 的 `GND` 接 `GROUND` |
| `PB12 (25)` | `SW1 (设置)` -> `GROUND` | 固件已开内部上拉，无需外接电阻 |
| `PB13 (26)` | `SW2 (上调)` -> `GROUND` | 主界面切换世界时区；状态页可测试蜂鸣器 |
| `PB14 (27)` | `SW3 (下调)` -> `GROUND` | 主界面反向切换世界时区 |
| `PB15 (28)` | `SW4 (返回)` -> `GROUND` | 主界面进入 `STATUS` 页；闹钟响铃时停止响铃 |

---

## 三、启动前必做的 2 项 Proteus 配置（缺一不可）

1. **配置 3.3V 隐藏电源轨**（STM32 仿真最容易漏的一步）：
   - 顶部菜单点 **`Design` -> `Configure Power Rails...`**
   - 在 `Name` 下拉框选 **`VCC/VDD`**，把 `Voltage` 改为 **`3.3`**；
   - 在左侧 `Unconnected power nets` 中选中 **`VDD`** 和 **`VDDA`**，点 `Add >>` 加入 `VCC/VDD`；
   - 切换 `Name` 到 **`GND`**，把 **`VSS`** 和 **`VSSA`**（如有）加入 `GND` -> 点 **`OK`**。
2. **加载仿真固件**：
   - 双击 **`U1 (STM32F103C8)`**：
   - **`Program File`**：选择本文件夹里的 **`RevH_Proteus_Sim.hex`**；
   - **`Crystal Frequency`**：填 **`8MHz`** -> 点 **`OK`**。

---

## 四、运行与交互验证

点击 Proteus 左下角 **▶（Play）** 运行仿真：
1. **OLED 实时点亮**：约 0.5~2 秒（仿真时间约 250ms）即显示：
   - 第一行：日期与星期（如 `2026-12-09 WED`）
   - 第二行：`BEI` 北京时间（大字体）
   - 第三行：`TOK` 东京时间（默认第二时区，按 **`上调`/`下调`** 可实时切换 `TOK / UTC / NYC / HNL / DEL / DXB`）
   - 第四行：`T 27.0C H042%`（来自 `DHT11` 实时读数，点 `DHT11` 上的红按钮改温度/湿度，屏幕会在 1~2 秒内同步变化）与闹钟状态 `AOFF`
2. **蜂鸣器实时测试**：在主界面按 **`返回 (SW4)`** 进入 `REV H PROTEUS` 状态页，再按 **`上调 (SW2)`** 即可触发蜂鸣器测试，观察 `PA6` 电平翻转与 `SOUNDER` 发声！
3. **调时 / 设闹钟**：在主界面按 **`设置 (SW1)`** 进入菜单，用 `上调`/`下调`/`设置`/`返回` 完整演示校时、切换世界时区与闹钟设置。
4. **若 Proteus 报 `DS1307` 相关警告或想最简验证**：直接删掉 `U4 (DS1307)` 及其晶振/电池即可——`RevH_Proteus_Sim.hex` 内置平滑软 RTC 兜底，无 `DS1307` 也能正常走时、点亮 OLED、读取 `DHT11` 和响应全部按键。
