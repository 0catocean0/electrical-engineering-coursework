# STM32 双时区电子钟底板 Rev G

用嘉立创 EDA 专业版的「导入专业版」打开 `STM32_Dual_Clock_RevG_CN.epro2`。工程内含中文原理图和双层 PCB，板框为 100 × 100 mm，按 1.6 mm 厚 FR-4 板设计。底板上焊接的电阻、电容、连接器和五个按键均为直插件，成品模块通过排针或短线连接。

## 元件布局

参照用户提供的 STM32 插件底板成品照片，核心板纵放在中上部，Type-C 朝上边，OLED 位于左下，四个操作键从左到右排在右下。参考用户提供的 51 工程 PCB，供电插口贴边，操作键集中成排，时钟和备用电池用同一模块。参考嘉立创相同核心板的插件实例，把安装孔、显示屏、按键和接口的位置先定下来，再排线和阻容。 [嘉立创插件项目的 PCB 布局](https://wiki.lceda.cn/zh-hans/course-projects/mcu32/32-coded-lock/circuit-design.html) · [开源 4square 电子钟装配](https://github.com/partypancake8/4square_production/blob/main/docs/BUILD.md)

## 按封装采购

| 位号 | 采购规格与安装方式 |
| --- | --- |
| U1 | 立创地阔星 `LCKFB-DKX-STM32F103C8T6`，配两条 2.54 mm 单排 1×20 直插排母。排距 15.24 mm。Type-C 口朝上边，SWD 朝下。 |
| J1、J2 | 2.54 mm 1×4 直插排针各一条。配母对母杜邦线。 |
| J3、J4 | 2.54 mm 1×3 直插排针各一条。配母对母杜邦线。 |
| SW1–SW5 | 推荐 ALPS `SKHHAMA010`，6×6×5 mm、四脚直插常开按键，适合 3.3 V 小电流输入。孔阵为 4.5 × 6.5 mm，长孔距方向为板上上下方向。四个操作键中心距 14 mm，复位键独立放在右侧。 |
| R1–R4 | 1/4 W 轴向直插电阻，成形孔距 10.16 mm。R4 为 10 kΩ，装在 PWM 信号与 3V3 之间，保持低电平触发模块在复位时关闭。R1–R3 各为 4.7 kΩ，上拉按模块实物决定。 |
| C1 | 100 nF 直插瓷片或独石电容，孔距 5.0 mm。 |
| C2 | 10 µF 径向直插电解电容，额定电压 ≥ 10 V，外径约 6.3 mm，孔距 2.5 mm。正极接丝印 `+`。 |

[地阔星官方封装](https://lceda.cn/component/0b8b7d4744ca4b6a8136c86193b3db60) · [ALPS SKHHAMA010 开关规格](https://tech.alpsalpine.com/c/products/detail/SKHHAMA010/) · [TDK C1 尺寸示例](https://product.tdk.com/en/search/capacitor/ceramic/lead-mlcc/info?part_no=FG28X7R1H104KNT00) · [KEMET C2 尺寸示例](https://content.kemet.com/datasheets/KEM_A4057_ESS.pdf)

地阔星官方套装内附两条 1×20 直排针及一条 1×4 SWD 弯排针，底板用的两条 1×20 排母单独购买。另备 10 cm 母对母杜邦线一排（四个模块共用 14 根）、USB-A 转 Type-C 数据线一条，以及一套带 SWD 线的 ST-LINK/V2 或 DAPLink 下载器。固定底板用 M3 尼龙柱四套，固定 RTC 用小扎带和绝缘垫。 [地阔星套装发货清单](https://item.szlcsc.com/24005615.html) · [排针和下载器接线](https://wiki.lckfb.com/zh-hans/dkx-stm32f103c8t6/beginner/)

## 安装和焊接

1. 将 1∶1 安装图按实际大小打印，先用尺确认标尺为 50 mm，再将核心板、屏幕和插头、按键及其他模块放到纸样上比对。
2. 元件放在正面，焊点在反面。先焊电阻和 C1，再焊开关、C2 及排针。用核心板或两条排针定位两条 U1 排母，先点焊各一脚并检查垂直度，再焊其余引脚。底板焊完后再插核心板和各模块。四角 Ø3.2 mm 安装孔可配 M3 铜柱或尼龙柱。
3. 断电检查 3V3 与 GND 之间是否有短路。仅插核心板，用 USB 供电测量各接口的 3.3 V。随后断电逐个接模块，核对模块标记和底板丝印。模块背面通过垫片与底板保持距离。

| 模块 | 参考本体 | PCB 预留区 | 安装方式 |
| --- | --- | --- | --- |
| 光子物联 0.96 寸 OLED | 商品图估算约 27.0 × 27.6 mm | 30 × 31 mm | 左下角正放，排针边朝上。J1 用直排针，短线向上折到 J1。四个 Ø2.4 mm 孔按 23.3 × 23.8 mm 参考孔距放置，商品照估算约 23.3 × 23.6 mm。先按实物对孔，孔位不合时可用绝缘背胶垫或外壳支架固定。 |
| DS3231 蓝色弯针板 | 用户商品图 38 × 22 mm | 24 × 40 mm | 左上区竖放，弯针朝上，短线接上方 J2。附近 Ø3.2 mm 孔可穿扎带。用绝缘垫抬高并给电池座留空间，装配后应可松开固定件独立取出模块。 |
| SNA311 无源蜂鸣器 | 33 × 13 mm | 54 × 16 mm，包含 J4 和插线空间 | 模块横放在框内右侧，排针朝左。J4 竖排在框内左侧，用三根短母对母杜邦线连接。纸样中的内侧细虚线表示模块本体，按此位置用绝缘垫固定。 |
| KY-001 温度板 | 约 15 × 25 mm | 17 × 27 mm | 右上区靠板边竖放，选直排针款，排针所在短边朝下接 J3。外壳在测温处留通风孔。 |

[光子物联同款商品图](https://tao.hooos.com/goods_55yyw72CxtyvNbOgyDT70ahMtV-63XvvVcymrYyQbvhz.html) · [同类四针 OLED 参考尺寸图](https://www.joy-it.net/files/files/Produkte/SBC-OLED01/SBC-OLED01_Datasheet_2022-01-06.pdf) · [SNA311 规格](https://www.chuangzaomi.com/product/53095.html) · [KY-001 厂商尺寸](https://joy-it.net/files/files/Produkte/SEN-KY001TS/SEN-KY001TS_Datasheet_2023-09-05.pdf)

## 底板连接器

下表从 PCB 顶面看，按标号 `1` 侧开始排列。信号以模块实物的丝印为准，针序有差异时逐根对接。模块统一由底板的 3.3 V 供电。

| 位号 | 从第 1 脚开始 | STM32 引脚 |
| --- | --- | --- |
| J1 OLED | GND、3V3、SCL、SDA | PB6 / PB7 |
| J2 RTC | SCL、SDA、3V3、GND | PB6 / PB7 |
| J3 温度 | GND、3V3、DQ | PA1 |
| J4 蜂鸣器 | GND、I/O、3V3 | PA6 |
| SW1–SW5 | 设置、上调、下调、返回、复位 | PB12、PB13、PB14、PB15、NRST |

- **J1** 按用户提供的光子物联 0.96 寸 SSD1306 四针 I²C 板，正面朝上时从左到右为 `GND、VCC、SCL、SDA`，其中 `VCC` 对应底板的 `3V3`。短线接 OLED 区上沿旁边的 J1。若购买的屏幕没有预焊针，配 2.54 mm 单排 1×4 排针和相应短线。
- **J2** 用用户照片中的 DS3231 蓝色 38 × 22 mm 弯针版。四根线从 `SCL` 开始，`32K` 和 `SQW` 留空。若用 CR2032，先向卖家确认电池座不会对电池充电。 [CR2032 厂商规格](https://energy.panasonic.com/na/business/products/lithium/coin-cr-standard/models/CR2032)
- **J3** 选 KY-001 三针板，商品图应显示 `−、+、S`，三个脚依次为 `GND、3V3、DQ`，其中 `S` 是数据。传感器用短线固定在外壳通风处或底板边缘，避开核心板和稳压器等发热部位。 [KY-001 厂商针序](https://sensorkit.joy-it.net/en/sensors/ky-001)
- **J4** 从底板正面看，自上向下为 `3V3、I/O、GND`，最下方是第 1 脚。选择 SNA311 同款 33 × 13 mm、3.3 V 可用、低电平导通的三针无源蜂鸣器。按丝印接 `3V3 → VCC`、`I/O → I/O`、`GND → GND`。固件将 PA6 的静音状态设为高电平，报警时输出 PWM。 [立创模块资料](https://wiki.lckfb.com/zh-hans/coloreasyduino/module/control/low-passive-buzzer.html) · [SNA311 实拍](https://www.chuangzaomi.com/product/53095.html) · [立创参考淘宝链接](https://item.taobao.com/item.htm?id=610194508058)

各版接口以板上丝印为准。确认线束两端的首脚，再插上插头。

### 裸装 DS18B20 接 J3

Rev G 的 J3 按 KY-001 成品模块接线设计。从底板丝印面看，J3 左到右为 `GND、3V3、DQ`。确认手中器件印有 `DS18B20` 后，将有字的平面朝自己、三脚朝下，裸传感器左到右为 `GND、DQ、VDD`。 [DS18B20 原厂引脚图](https://www.analog.com/media/en/technical-documentation/data-sheets/ds18b20.pdf#page=1)

| 裸装 DS18B20 的脚位 | Rev G 底板 J3 |
| --- | --- |
| 左脚 `GND` | 左孔 `GND` |
| 中脚 `DQ` | 右孔 `DQ` |
| 右脚 `VDD` | 中孔 `3V3` |

先断开 USB，拔下整排直插的裸传感器。保留底板已焊好的排母，将三根短线按上表对应连接，裸露接头分别套热缩管，避免碰在一起。裸装 DS18B20 需要数据上拉，R3 焊一只 4.7 kΩ。若 R3 已焊 4.7 kΩ，保留原件即可。 [DS18B20 外部供电接法](https://www.analog.com/media/en/technical-documentation/data-sheets/ds18b20.pdf#page=7)

### DHT11 模块接 J3

DHT11 温湿度模块可通过短线接到 J3。选择明确支持 3.3 V、带数据上拉电阻的三针成品模块，按下表逐根接线。各厂模块的三针排列可能不同，以所购模块的 VCC、GND、DATA 或 S 丝印为准。

| Rev G 的 J3 引脚 | DHT11 模块引脚 |
| --- | --- |
| GND | GND 或 − |
| 3V3 | VCC 或 ＋ |
| DQ，连接 STM32 PA1 | DATA、OUT 或 S |

模块已有数据上拉时，底板 R3 留空。模块没有上拉时，在 R3 焊 4.7 kΩ，使 DATA 上拉到 3.3 V。供电和信号均按 3.3 V 接法。首次读取在上电至少 1 秒后进行，读取间隔设为 3 秒。固件需要使用 DHT11 的单线通信时序和校验，并增加湿度显示，现有工程中尚未编写该固件。模块外形及安装孔按实物核对，原测温框为 KY-001 参考尺寸，可用短线将 DHT11 固定在通风的板边位置。 [奥松 DHT11 原厂手册](https://aosong.com/userfiles/files/media/DHT11数字温湿度传感器模块.pdf)

如果 OLED 或 RTC 已提供 I²C 上拉，R1、R2 可空焊。两者都没有上拉时装 R1、R2。温度模块没有 DQ 上拉时装 R3。下载程序使用核心板自带的 SWD。实际焊接、插装与上电结果待样板验证。

## 设计检查

Rev G 工程回读确认 J4 编号与网络、其他元件坐标和原理图电气连接与 Rev F 一致。离线通过 11 个网络的连通、铜间距和钻孔检查。按 SNA311 参考外形核算，J4 到模块本体预留 14.6 mm。Rev G 的嘉立创 EDA DRC 待导入后运行。

装配纸样 `Assembly_RevG_CN_1to1.pdf` 按 100% 比例打印，用 50 mm 标尺核对。OLED 固定孔、各模块排针和杜邦插头尺寸用所购实物核对，实物焊接和上电待打样后验证。
