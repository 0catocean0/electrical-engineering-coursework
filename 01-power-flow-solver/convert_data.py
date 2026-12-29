import os
import re
import sys

# 定位根目录及原始/输出数据目录
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
SRC_DIR = os.path.join(BASE_DIR, "run case")
OUT_DIR = os.path.join(BASE_DIR, "data")


# 从 .m 文本中提取指定字段并清洗注释与分号
def extract_matrix(text, field_name):
    pattern = rf"(?:mpc\.)?{field_name}\s*=\s*\[(.*?)\]\s*;?"
    m = re.search(pattern, text, flags=re.DOTALL)
    if not m:
        raise ValueError(f"未找到字段 {field_name}")

    lines = []
    for raw in m.group(1).splitlines():
        line = raw.split("%", 1)[0].replace(";", "").strip()
        if line:
            lines.append(line)
    return lines


def convert_one(name):
    # 读取单个 MATPOWER 原始 .m 文件
    src_path = os.path.join(SRC_DIR, name + ".m")
    with open(src_path, "r", encoding="utf-8", errors="ignore") as f:
        text = f.read()

    # 提取基准容量及母线、发电机、支路三张数据表
    m_base = re.search(r"(?:mpc\.)?baseMVA\s*=\s*([0-9.eE+-]+)", text)
    if not m_base:
        raise ValueError("未找到字段 baseMVA")
    base = m_base.group(1).strip()
    bus_lines = extract_matrix(text, "bus")
    gen_lines = extract_matrix(text, "gen")
    br_lines = extract_matrix(text, "branch")

    # 按四段式纯文本格式写入 data/*.txt
    os.makedirs(OUT_DIR, exist_ok=True)
    out_path = os.path.join(OUT_DIR, name + ".txt")
    with open(out_path, "w", encoding="utf-8") as out:
        out.write("[BASE]\n" + base + "\n\n")
        out.write("[BUS]\n" + "\n".join(bus_lines) + "\n\n")
        out.write("[GEN]\n" + "\n".join(gen_lines) + "\n\n")
        out.write("[BRANCH]\n" + "\n".join(br_lines) + "\n")

    return out_path, len(bus_lines), len(gen_lines), len(br_lines)


def print_finish_box(results):
    # 组织转换结果明细文本
    lines = [
        "数据转换完毕！",
        f"共成功转换 {len(results)} 个算例文件",
        f"存放目录: {OUT_DIR}",
        "-" * 64,
    ]
    for name, out_path, nb, ng, nbr in results:
        lines.append(f"  [完成] {name}.txt  ({nb} 节点 / {ng} 机组 / {nbr} 支路)")
        lines.append(f"         路径: {out_path}")

    # 按终端中英文显示宽度绘制带边框的汇总框
    width = max(len(s.encode("gbk", errors="ignore")) for s in lines) + 4
    border = "+" + "=" * width + "+"
    print("\n" + border)
    for s in lines:
        pad = width - len(s.encode("gbk", errors="ignore")) - 2
        print("| " + s + " " * max(pad, 0) + " |")
    print(border + "\n")


# 主入口：转换命令行指定算例或全部 .m 文件
if __name__ == "__main__":
    if len(sys.argv) > 1:
        cases = sys.argv[1:]
    else:
        cases = sorted(
            os.path.splitext(f)[0]
            for f in os.listdir(SRC_DIR)
            if f.lower().endswith(".m")
        )

    results = []
    for name in cases:
        out_path, nb, ng, nbr = convert_one(name)
        results.append((name, out_path, nb, ng, nbr))

    print_finish_box(results)
