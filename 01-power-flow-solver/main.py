import os
import sys

# 获取当前主脚本所在绝对目录作为项目根目录，并将其加入 sys.path
# 确保无论在哪个工作目录下运行，或将项目拷贝到其他电脑，都能正确导入 src/ 下的模块
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
if BASE_DIR not in sys.path:
    sys.path.insert(0, BASE_DIR)

# 分别定位清洗后的算例输入目录（data/*.txt）与潮流报表输出目录（results/*_result.txt）
DATA_DIR = os.path.join(BASE_DIR, "data")
RESULT_DIR = os.path.join(BASE_DIR, "results")

# 导入潮流计算四大核心模块：数据解析、导纳矩阵建模、牛拉求解器、结果后处理与报表输出
from src.io_parser import load_case
from src.network import make_ybus
from src.nr_solver import run_pf
from src.report import print_and_save


# 执行单个算例的完整潮流计算流水线（读数据 -> 建导纳矩阵 -> 牛拉迭代求解 -> 反算潮流并存盘）
# 参数 name 为算例名（不含 .txt 后缀），flat_start 控制是否强制采用平启动初值
def solve_case(name, flat_start=False):
    print(f"\n>>> 算例: {name}")

    # 1. 读取 data/<name>.txt，完成节点重编号、净注入功率标幺化及平衡/PV/PQ节点分类
    data_path = os.path.join(DATA_DIR, name + ".txt")
    data = load_case(data_path)

    # 2. 按支路追加法构造稀疏节点导纳矩阵 ybus，并缓存各支路导纳参数 br_y 供后处理复用
    ybus, br_y = make_ybus(data)

    # 3. 调用极坐标牛顿-拉夫逊法求解节点电压（收敛容差 1e-8 p.u.，最大迭代 20 次）
    res = run_pf(data, ybus, tol=1e-8, max_it=20, flat_start=flat_start)

    # 4. 确保输出目录存在，反算发电出力、支路潮流与网损，在终端打印摘要并将完整报表写入磁盘
    os.makedirs(RESULT_DIR, exist_ok=True)
    out_path = os.path.join(RESULT_DIR, name + "_result.txt")
    stats = print_and_save(data, br_y, res, out_path)
    return res, stats, out_path


# 按 GBK 字节数计算终端真实显示宽度（中文占 2 列、ASCII 占 1 列），并按对齐方式补齐空格
def _pad(text, width, align="left"):
    disp_w = len(str(text).encode("gbk", errors="ignore"))
    gap = max(width - disp_w, 0)
    if align == "right":
        return " " * gap + str(text)
    if align == "center":
        left = gap // 2
        return " " * left + str(text) + " " * (gap - left)
    return str(text) + " " * gap


# 将所有已计算算例的关键指标整理成对齐表格，并附带结果文件路径清单打印在边框内
def print_summary_box(summary):
    # 统计收敛算例个数，并定义汇总表各列的（表头名称, 显示列宽, 对齐方式）
    n_ok = sum(1 for item in summary if item["ok"])
    cols = [
        ("算例", 17, "left"),
        ("节点", 7, "right"),
        ("状态", 7, "center"),
        ("迭代", 6, "right"),
        ("最大误差(p.u.)", 15, "right"),
        ("耗时(s)", 9, "right"),
        ("有功网损(MW)", 13, "right"),
        ("电压区间(p.u.)", 16, "right"),
    ]
    header = " ".join(_pad(name, w, al) for name, w, al in cols)
    rule_w = len(header.encode("gbk", errors="ignore"))

    # 组装顶部概况、表头与逐算例核心指标行（节点数、收敛状态、迭代次数、误差、耗时、网损、电压范围）
    lines = [
        f"潮流计算完毕！共完成 {len(summary)} 个算例，其中 {n_ok} 个成功收敛。",
        f"结果存放目录: {RESULT_DIR}",
        "-" * rule_w,
        header,
        "-" * rule_w,
    ]
    for item in summary:
        st = item["stats"]
        vals = [
            item["name"],
            str(st["nb"]),
            "收敛" if item["ok"] else "未收敛",
            str(item["iters"]),
            f"{item['mis']:.3e}",
            f"{item['rt']:.4f}",
            f"{st['p_loss']:.2f}",
            f"{st['v_min']:.3f} ~ {st['v_max']:.3f}",
        ]
        lines.append(" ".join(_pad(v, w, al) for v, (_, w, al) in zip(vals, cols)))

    # 追加各算例的发电/负荷/网损简况及完整结果文件路径
    lines.append("-" * rule_w)
    lines.append("详细结果文件清单:")
    for item in summary:
        st = item["stats"]
        lines.append(
            f"  [完成] {item['name']}_result.txt  "
            f"(发电 {st['p_gen']:.1f} MW / 负荷 {st['p_load']:.1f} MW / 网损 {st['p_loss']:.2f} MW)"
        )
        lines.append(f"         路径: {item['out_path']}")

    # 根据最长行的 GBK 显示宽度计算外框宽度，并逐行补齐右侧空格打印完整边框
    width = max(len(s.encode("gbk", errors="ignore")) for s in lines) + 4
    border = "+" + "=" * width + "+"
    print("\n" + border)
    for s in lines:
        pad = width - len(s.encode("gbk", errors="ignore")) - 2
        print("| " + s + " " * max(pad, 0) + " |")
    print(border + "\n")


# 程序主入口：支持命令行指定算例名（如 python main.py case4gs case118），未传参时默认依次求解全部 4 个标准算例
if __name__ == "__main__":
    case_list = sys.argv[1:] if len(sys.argv) > 1 else [
        "case4gs", "case118", "case1888rte", "case13659pegase"
    ]

    # 逐个调用 solve_case 执行潮流计算（默认使用算例初值，若未收敛则在 run_pf 内部自动回退平启动重算）
    # 收集每个算例的收敛标志、迭代次数、最终最大不平衡量、运行耗时及统计摘要
    summary = []
    for name in case_list:
        res, stats, out_path = solve_case(name, flat_start=False)
        summary.append({
            "name": name, "ok": res["converged"], "iters": res["iters"],
            "mis": res["history"][-1][1], "rt": res["runtime"],
            "stats": stats, "out_path": out_path,
        })

    # 全部算例计算结束后，在终端统一打印带边框的总汇总表与结果文件清单
    print_summary_box(summary)
