#使用支路追加法，构建稀疏导纳矩阵 Ybus
import cmath

from src.io_parser import load_case


# 向稀疏导纳矩阵累加复数导纳
def add_y(ybus, r, c, v):
    ybus[r][c] = ybus[r].get(c, 0j) + v


def make_ybus(data):
    # 初始化基准容量与稀疏导纳矩阵
    base = data["baseMVA"]
    bus = data["bus"]
    nb = len(bus)
    ybus = [{} for _ in range(nb)]

    # 节点对地并联元件换算为标幺导纳并加入对角元
    for i, b in enumerate(bus):
        gs = b.gs / base
        bs = b.bs / base
        if gs != 0.0 or bs != 0.0:
            add_y(ybus, i, i, complex(gs, bs))

    # 然后遍历支路，跳过停运支路
    br_y = []
    for br in data["branch"]:
        if br.status <= 0:
            br_y.append((0j, 0j, 0j, 0j))
            continue
        if br.r == 0.0 and br.x == 0.0:
            raise ValueError(f"支路 {bus[br.fbus].id}-{bus[br.tbus].id} 串联阻抗为零，无法形成导纳")

        # 计算支路串联导纳、半充电电纳与复变比
        ys = 1.0 / complex(br.r, br.x)
        yc = complex(0.0, br.b / 2.0)
        k = 1.0 if br.ratio == 0.0 else br.ratio
        tap = cmath.rect(k, br.shift)

        # 按复变比 π 型等值电路计算支路四导纳
        ytt = ys + yc
        yff = ytt / (k * k)
        yft = -ys / tap.conjugate()
        ytf = -ys / tap

        # 将支路导纳追加至 Ybus 并缓存至 br_y
        add_y(ybus, br.fbus, br.fbus, yff)
        add_y(ybus, br.tbus, br.tbus, ytt)
        add_y(ybus, br.fbus, br.tbus, yft)
        add_y(ybus, br.tbus, br.fbus, ytf)
        br_y.append((yff, yft, ytf, ytt))

    return ybus, br_y


# 打印各算例导纳矩阵阶数与非零元数
if __name__ == "__main__":
    for name in ["case4gs", "case118", "case1888rte", "case13659pegase"]:
        ybus, _ = make_ybus(load_case("data/" + name + ".txt"))
        nnz = sum(len(row) for row in ybus)
        print(name, "阶数:", len(ybus), "非零元:", nnz)
