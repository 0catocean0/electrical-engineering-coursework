from collections import namedtuple
import math

# 定义母线、发电机、支路的数据结构
Bus = namedtuple("Bus", ["id", "type", "pd", "qd", "gs", "bs", "vm", "va"])
Gen = namedtuple("Gen", ["bus", "pg", "qg", "qmax", "qmin", "vg", "status", "pmax"])
Branch = namedtuple("Branch", ["fbus", "tbus", "r", "x", "b", "ratio", "shift", "status"])


# 将数据段文本解析为浮点数二维列表
def _parse_lines(block):
    rows = []
    for raw in block.splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or line.startswith("%"):
            continue
        rows.append([float(x) for x in line.split()])
    return rows


def load_case(filepath):
    # 读取四段式文本文件并拆分基准容量及三张表
    with open(filepath, "r", encoding="utf-8") as f:
        text = f.read()

    base = float(text.split("[BASE]")[1].split("[BUS]")[0].strip())
    bus_rows = _parse_lines(text.split("[BUS]")[1].split("[GEN]")[0])
    gen_rows = _parse_lines(text.split("[GEN]")[1].split("[BRANCH]")[0])
    br_rows = _parse_lines(text.split("[BRANCH]")[1])

    # 解析母线参数并建立外部母线号到连续内部下标的映射
    bus = []
    id_map = {}
    for c in bus_rows:
        ext_id = int(c[0])
        id_map[ext_id] = len(bus)
        bus.append(Bus(
            id=ext_id, type=int(c[1]),
            pd=c[2], qd=c[3],
            gs=c[4], bs=c[5],
            vm=c[7], va=math.radians(c[8]),
        ))

    # 解析发电机与支路参数并转换内部节点号和弧度
    gen = [
        Gen(
            bus=id_map[int(c[0])], pg=c[1], qg=c[2],
            qmax=c[3], qmin=c[4], vg=c[5], status=int(c[7]), pmax=c[8],
        )
        for c in gen_rows
    ]

    branch = [
        Branch(
            fbus=id_map[int(c[0])], tbus=id_map[int(c[1])],
            r=c[2], x=c[3], b=c[4],
            ratio=c[8], shift=math.radians(c[9]),
            status=int(c[10]),
        )
        for c in br_rows
    ]

    # 计算各节点标幺净注入功率（在线发电减去负荷）
    nb = len(bus)
    p_spec = [-b.pd / base for b in bus]
    q_spec = [-b.qd / base for b in bus]
    has_gen = [False] * nb

    for g in gen:
        if g.status > 0:
            has_gen[g.bus] = True
            p_spec[g.bus] += g.pg / base
            q_spec[g.bus] += g.qg / base

    # 按节点类型与在线机组状态划分平衡、PV 与 PQ 节点
    ref, pv, pq = [], [], []
    for i, b in enumerate(bus):
        if b.type == 3 and has_gen[i]:
            ref.append(i)
        elif b.type == 2 and has_gen[i]:
            pv.append(i)
        else:
            pq.append(i)

    return {
        "baseMVA": base, "bus": bus, "gen": gen, "branch": branch,
        "ref": ref, "pv": pv, "pq": pq, "P_spec": p_spec, "Q_spec": q_spec,
    }


# 独立自检：打印各算例节点规模与分类统计
if __name__ == "__main__":
    for name in ["case4gs", "case118", "case1888rte", "case13659pegase"]:
        d = load_case("data/" + name + ".txt")
        print(name, "节点:", len(d["bus"]), "平衡:", len(d["ref"]), "PV:", len(d["pv"]), "PQ:", len(d["pq"]))
