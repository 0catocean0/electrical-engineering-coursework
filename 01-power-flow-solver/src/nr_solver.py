import math
import time

from src.io_parser import load_case
from src.network import make_ybus
from src.sparse_lu import min_degree_order, solve_sparse


def calc_power(ybus, vm, va):
    # 将极坐标节点电压转换为直角坐标实部与虚部
    nb = len(vm)
    vr = [vm[i] * math.cos(va[i]) for i in range(nb)]
    vi = [vm[i] * math.sin(va[i]) for i in range(nb)]

    # 遍历稀疏导纳矩阵非零邻居，计算各节点注入电流与有功/无功功率
    P_calc = [0.0] * nb
    Q_calc = [0.0] * nb
    for i in range(nb):
        ir = 0.0
        ii = 0.0
        for j, y in ybus[i].items():
            g, b = y.real, y.imag
            ir += g * vr[j] - b * vi[j]
            ii += g * vi[j] + b * vr[j]
        P_calc[i] = vr[i] * ir + vi[i] * ii
        Q_calc[i] = vi[i] * ir - vr[i] * ii

    return P_calc, Q_calc


def make_jacobian(ybus, vm, va, P_calc, Q_calc, bus_order, p_idx, q_idx):
    # 初始化稀疏雅可比矩阵并预计算各节点相角三角函数值
    n = len(p_idx) + len(q_idx)
    rows = [{} for _ in range(n)]
    cos_a = [math.cos(a) for a in va]
    sin_a = [math.sin(a) for a in va]

    for i in bus_order:
        # 定位当前节点的有功/无功方程行并跳过平衡节点列
        pi = p_idx[i]
        qi = q_idx.get(i, -1)
        vmi = vm[i]
        ci, si = cos_a[i], sin_a[i]
        row_p = rows[pi]
        row_q = rows[qi] if qi >= 0 else None

        for j, y in ybus[i].items():
            if j not in p_idx:
                continue
            pj = p_idx[j]
            qj = q_idx.get(j, -1)
            g, b = y.real, y.imag

            # 填充主对角块偏导数 H_ii、N_ii、J_ii、L_ii
            if i == j:
                row_p[pj] = -Q_calc[i] - b * vmi * vmi
                if qi >= 0:
                    row_p[qi] = P_calc[i] / vmi + g * vmi
                    row_q[pj] = P_calc[i] - g * vmi * vmi
                    row_q[qi] = Q_calc[i] / vmi - b * vmi
            else:
                # 填充非对角块偏导数 H_ij、N_ij、J_ij、L_ij
                c_ij = ci * cos_a[j] + si * sin_a[j]
                s_ij = si * cos_a[j] - ci * sin_a[j]
                vmj = vm[j]
                A = g * c_ij + b * s_ij
                C = g * s_ij - b * c_ij

                row_p[pj] = vmi * vmj * C
                if qj >= 0:
                    row_p[qj] = vmi * A
                if qi >= 0:
                    row_q[pj] = -vmi * vmj * A
                    if qj >= 0:
                        row_q[qj] = vmi * C

    return rows


def newton_iterate(data, ybus, bus_order, p_idx, q_idx, vm, va, tol, max_it):
    # 初始化牛顿-拉夫逊迭代状态与收敛记录
    n = len(p_idx) + len(q_idx)
    P_spec, Q_spec = data["P_spec"], data["Q_spec"]
    converged = False
    history = []

    for it in range(max_it + 1):
        # 计算节点注入功率与有功/无功不平衡量
        P_calc, Q_calc = calc_power(ybus, vm, va)

        rhs = [0.0] * n
        for i in bus_order:
            rhs[p_idx[i]] = P_spec[i] - P_calc[i]
            if i in q_idx:
                rhs[q_idx[i]] = Q_spec[i] - Q_calc[i]

        # 记录最大功率偏差并判断收敛或达到迭代上限
        max_mis = max(abs(v) for v in rhs) if rhs else 0.0
        history.append((it, max_mis))
        if max_mis < tol:
            converged = True
            break
        if it == max_it:
            break

        # 组装雅可比矩阵并稀疏求解修正量，异常或大步长时提前退出
        J = make_jacobian(ybus, vm, va, P_calc, Q_calc, bus_order, p_idx, q_idx)
        try:
            dx = solve_sparse(J, rhs, in_place=True)
        except ValueError:
            break
        if max(abs(v) for v in dx) > 5.0:
            break

        # 更新各活动节点电压相角与 PQ 节点电压幅值
        for i in bus_order:
            va[i] += dx[p_idx[i]]
            if i in q_idx:
                vm[i] += dx[q_idx[i]]

    return converged, vm, va, P_calc, Q_calc, history


# 将平衡节点与 PV 节点电压幅值设定为在线机组目标电压 Vg
def set_gen_vg(vm, gen, controlled_buses):
    for g in gen:
        if g.status > 0 and g.bus in controlled_buses:
            vm[g.bus] = g.vg


# 构造平启动电压初值（幅值 1.0、相角对齐平衡节点）
def _make_flat_start(data, controlled_buses):
    nb = len(data["bus"])
    ref_va = data["bus"][data["ref"][0]].va if data["ref"] else 0.0
    vm = [1.0] * nb
    va = [ref_va] * nb
    set_gen_vg(vm, data["gen"], controlled_buses)
    return vm, va


def run_pf(data, ybus, tol=1e-8, max_it=20, flat_start=False):
    # 校验平衡节点并完成节点最小度排序与交错方程编号
    t0 = time.perf_counter()
    if not data["ref"]:
        raise ValueError("算例中缺少有效的平衡节点（含在线发电机），无法求解潮流")

    pq_set = set(data["pq"])
    controlled = set(data["ref"]) | set(data["pv"])

    bus_order = min_degree_order(ybus, data["pv"] + data["pq"])
    p_idx, q_idx = {}, {}
    n = 0
    for i in bus_order:
        p_idx[i] = n
        n += 1
        if i in pq_set:
            q_idx[i] = n
            n += 1

    # 按指定初值执行迭代求解，算例初值不收敛时自动回退平启动
    if flat_start:
        vm, va = _make_flat_start(data, controlled)
        converged, vm, va, P_calc, Q_calc, history = newton_iterate(
            data, ybus, bus_order, p_idx, q_idx, vm, va, tol, max_it)
    else:
        vm = [b.vm for b in data["bus"]]
        va = [b.va for b in data["bus"]]
        set_gen_vg(vm, data["gen"], controlled)
        converged, vm, va, P_calc, Q_calc, history = newton_iterate(
            data, ybus, bus_order, p_idx, q_idx, vm, va, tol, max_it)

        if not converged:
            vm, va = _make_flat_start(data, controlled)
            converged, vm, va, P_calc, Q_calc, history = newton_iterate(
                data, ybus, bus_order, p_idx, q_idx, vm, va, tol, max_it)

    return {
        "converged": converged, "iters": history[-1][0],
        "runtime": time.perf_counter() - t0, "vm": vm, "va": va,
        "P_calc": P_calc, "Q_calc": Q_calc, "history": history,
    }


# 独立自检：求解全部 4 个算例并输出收敛情况与耗时
if __name__ == "__main__":
    for name in ["case4gs", "case118", "case1888rte", "case13659pegase"]:
        data = load_case("data/" + name + ".txt")
        ybus, _ = make_ybus(data)
        res = run_pf(data, ybus)
        print(f"{name:16s} | 收敛={res['converged']} | 迭代={res['iters']}次 | "
              f"误差={res['history'][-1][1]:.2e} | 耗时={res['runtime']:.4f}s")
