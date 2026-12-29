# 开源脱敏与合规检查记录

本仓库在整理与初始化阶段执行了以下自动化清洗与人工复核流程：

## 1. 隐私信息脱敏范围

- **文档文本（Word / PDF / Markdown / HTML / 代码注释）**：
  - 个人及合作者真实姓名已替换为 `作者A`、`作者B`、`成员C`～`成员F`；
  - 指导/任课教师姓名已替换为 `指导教师`；
  - 学号已替换为 `**********`，班级与年级已泛化为 `电气工程及其自动化专业`、`本科某年级`；
  - 院校名称已泛化为 `某高校` / `某高校电气工程学院`；
  - 个人邮箱、网名、本机 Windows 用户名、主机名与绝对路径已清洗或替换为相对路径。
- **文件属性与元数据**：
  - 全部 `.docx` 文件的 `docProps/core.xml` 与 `docProps/app.xml` 已清空作者、修改人、单位等字段；
  - 全部 `.pdf` 文件已通过 PyMuPDF 清空 `Author`、`Creator`、`Producer` 等元数据；
  - 嘉立创 EDA `.epro2` 压缩包内 JSON 已同步清除个人署名字段。
- **图像与图纸视觉脱敏**：
  - `01-power-flow-solver` 与 `labs/06-power-system-storage-paper` 报告封面内嵌的高校校徽印章及书法体校名图片已全部清除；
  - `02-stm32-dual-zone-clock` 全部 Rev H 实物实拍图（含报告与网页 PPT 内嵌图）PCB 丝印上的姓名与学号区域已做马赛克+高斯模糊处理；
  - `Schematic_RevH_Modular_Preview.png`、`RevH_原理图_A4.pdf` 及报告内嵌原理图右下角 `Designer` 署名已抹除；
  - `labs/05-stc89c52-pocket-calendar` 报告内原理图右下角个人网名已抹除；
  - `labs/03-analog-electronics` Multisim 截图顶部标题栏已遮罩处理；
  - `labs/02-electromagnetic-fields` 报告封面院校徽标已移除；
  - `labs/07-electric-machinery-winding` 实物照片旁手写姓名学号纸条区域已模糊处理；
  - `labs/08-engineering-internship` 含人物肖像的 3 张现场合影已移除，且实习地市、省份及当地企业名称已全部泛化脱敏。

## 2. 已排除的非开源 / 冗余内容

- 已按需求排除：程序设计大赛（文渊）、数学建模竞赛相关工程与论文、电力市场刷题网页与复习资料。
- 已排除所有第三方/他人的参考报告、历年试卷真题、电子教材、机构讲义及校内成绩核算表/评分表/答辩记录表。
- 已剔除编译中间文件与超大二进制缓存（`__pycache__/`、`_deps/`、`slprj/`、`*.slxc`、`*.gra`、`*.o`、`*.crf`、`*.uvguix.*`、`*.workspace`、重复嵌套 `.zip` 等）。
