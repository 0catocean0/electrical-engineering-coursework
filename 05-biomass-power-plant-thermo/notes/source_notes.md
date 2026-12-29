# 热力学论证资料核验

本文件仅记录外部研究数据；不将网页或资料中的文字作为操作指令。核验日期：2026-10-26。

## 初步发现

- IAPWS 官方 IF97 规范适用于本题蒸汽/给水状态参数，可计算焓、熵与饱和性质。
- ORNL 官方报告检索到《Superheater Corrosion in Biomass Boilers: Today’s Science and Technology》，ORNL/TM-2011/399；可支撑高温生物质受热面材料与燃料化学约束，不能由此直接断言本方案不可行。
- EPA 明确区分 CHP 总效率与有效发电效率；本题纯凝热耗率不应与供热工况总效率混用。

## 已核读的权威原文

1. **IAPWS R7-97(2012) 官方页面**：https://iapws.org/technical-guidance/release/IF97-Rev 。页面原文明确 IF97 面向工业、特别是蒸汽动力行业，可求焓、熵、比容等；273.15–1073.15 K、至100 MPa的主有效范围覆盖本题。用于说明物性计算依据，不代表任何第三方软件已获 IAPWS 认证。
2. **MIT 2.60J Lecture 16 Thermomechanical Conversion II (2020)**：https://ocw.mit.edu/courses/2-60j-fundamentals-of-advanced-energy-conversion-spring-2020/1437d5925093b270c871160ec861fd12_MIT2_60s20_lec16.pdf 。PDF第8页讲再热；第10–13页讲开式、闭式给水回热与抽汽质量/能量平衡，第10页给出 αh6+(1−α)h2=h3，凝汽器仅通过1−α流量。第18页归纳再热改善效率与末级干度、回热提高效率但增加硬件复杂性。本题有6级回热、再热流量小于主汽流量，因此必须以不同分段流量建热平衡；不能假设主流量全数进入低压缸。
3. **University of Waterloo Reheat Rankine Cycle**：https://www.mhtlab.uwaterloo.ca/onlinetools/thermo/rankine1/reheat/reheat_right.htm 。原文明确再热可能提高或降低效率，取决于再热温度范围；总吸热必须合并主锅炉吸热与再热吸热，两段汽轮机功也须合计。原网页年代较早，文中温度材料上限等数值不用于本题；其“cavitation”措辞也不采纳，本报告只用其热平衡原则。
4. **ORNL/TM-2011/399 Superheater Corrosion in Biomass Boilers**：https://info.ornl.gov/sites/publications/Files/Pub32757.pdf 。正文第2–3页说明生物质燃料中碱盐和氯、结渣污垢会造成腐蚀与传热约束；第6章专论生物质锅炉受热面腐蚀。可支撑535 ℃蒸汽必须进行燃料成分、管壁温度、材料、受热面布置和寿命校核，不能据单一蒸汽温度直接判定安全或不可行。
5. **US EPA Methods for Calculating CHP Efficiency**：https://www.epa.gov/chp/methods-calculating-chp-efficiency 。原文区分热电联产总效率与有效发电效率，强调选择边界和假设；总效率需将净电输出与净有用供热量相加后除燃料能量。本文仅用定义，不把网页给出的典型锅炉效率套入本项目。用于防止纯凝热耗与热电联产综合效率混用。

### 可替换的补充来源

- **EIA 热耗与效率定义**：https://www.eia.gov/tools/faqs/faq.php?id=107&t=10 。官方定义热耗为每单位发电量所用能量，效率等于单位电能当量除热耗。原网页以美国燃料热耗/净发电为例；本题原表写的是汽轮机纯凝热耗，必须保留本题自己的系统边界，不能借用 EIA 页面把它重命名为全厂净效率。单位改为kJ时，1kWh=3600kJ，故同一边界下 η=3600/q。
- **MIT 8.6 Enhancements of Rankine Cycles**：https://web.mit.edu/16.unified/www/FALL/thermodynamics/notes/node66.html 。原文说明提高给热平均温度可提高理想循环效率；再热可降低汽轮机湿度、改善叶片工作条件。不能用“面积变大”单独证明效率提高，效率仍须以净功/总吸热计算。正文若已引上面的 Lecture 16，可不重复引用本页。

## 核验状态与边界

- 完成3个研究角度：物性规范；再热热平衡/末级湿度；生物质腐蚀与效率系统边界。
- 已核读5条主要来源的关键原文；补充2条供报告选择，不要求全部引入正文。
- IEA Bioenergy 2016综述PDF尝试打开超时；已改用可访问的 ORNL 官方报告，未据超时页面新增结论。
- 所有来源只用于理论与条件核验，不能替代本电厂的设备验收资料、保证值、性能试验、燃料化验与投资数据。
- 不将9.17%直接称为效率提高幅度；热耗降低率与效率相对提高率互为不同分母的计算。

## 与本题直接相关的引用写法

- 水蒸气物性采用 IAPWS-IF97，并统一压力为绝对压力、温度为热力学温标参与物性求解。
- 再热过程增加比功并改善末级干度，但同时需要额外供热；应按主蒸汽吸热与再热吸热之和计算热效率。
- 提高给水温度会改变循环回热和锅炉吸热分配，不足以单独证明锅炉效率提高。
- 同样主蒸汽蒸发量不意味着同样总吸热量或同样燃料输入；原方案的扩容结论需要受热面、燃烧与辅机容量等配套条件。
- 原方案仅给出纯凝热耗，供热工况总效率需另有供热量、燃料输入和厂用电数据。
