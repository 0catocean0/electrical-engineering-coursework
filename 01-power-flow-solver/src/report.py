import cmath
import math


def calc_details(data, br_y, res):
    # 提取电网参数并标记含在线机组的母线
    base = data["baseMVA"]
    bus, gen, branch = data["bus"], data["gen"], data["branch"]
    vm, va = res["vm"], res["va"]
    nb = len(bus)

    has_gen = [False] * nb
    for g in gen:
        if g.status > 0:
            has_gen[g.bus] = True

    # 反算各发电母线实际出力并统计节点并联元件注入功率
    pg_bus = [0.0] * nb
    qg_bus = [0.0] * nb
    p_shunt, q_shunt = 0.0, 0.0
    for i, b in enumerate(bus):
        if has_gen[i]:
            pg_bus[i] = res["P_calc"][i] * base + b.pd
            qg_bus[i] = res["Q_calc"][i] * base + b.qd
        v2 = vm[i] * vm[i]
        p_shunt -= v2 * b.gs
        q_shunt += v2 * b.bs

    # 逐条支路计算首末端复功率、串联损耗与充电无功
    V = [cmath.rect(vm[i], va[i]) for i in range(nb)]
    br_flow = []
    q_chg_tot = 0.0
    for idx, br in enumerate(branch):
        f_id, t_id = bus[br.fbus].id, bus[br.tbus].id
        if br.status <= 0:
            br_flow.append([f_id, t_id, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
            continue

        yff, yft, ytf, ytt = br_y[idx]
        vf, vt = V[br.fbus], V[br.tbus]
        sf = vf * (yff * vf + yft * vt).conjugate() * base
        st = vt * (ytf * vf + ytt * vt).conjugate() * base

        # 经复变比折算计算串联电流与有功/无功损耗
        k = 1.0 if br.ratio == 0.0 else br.ratio
        tap = cmath.rect(k, br.shift)
        i2 = abs((vf / tap - vt) / complex(br.r, br.x)) ** 2
        p_loss = i2 * br.r * base
        q_loss = i2 * br.x * base
        q_chg_tot += ((vm[br.fbus] / k) ** 2 + vm[br.tbus] ** 2) * (br.b / 2.0) * base

        br_flow.append([f_id, t_id, sf.real, sf.imag, st.real, st.imag, p_loss, q_loss])

    return {
        "has_gen": has_gen, "pg_bus": pg_bus, "qg_bus": qg_bus,
        "p_shunt": p_shunt, "q_shunt": q_shunt, "q_chg": q_chg_tot, "br_flow": br_flow,
    }


def build_report(data, br_y, res):
    # 反算潮流明细并统计全网设备数量与功率汇总
    bus, gen, branch = data["bus"], data["gen"], data["branch"]
    vm = res["vm"]
    va_deg = [math.degrees(a) for a in res["va"]]
    ref_set = set(data["ref"])
    det = calc_details(data, br_y, res)
    nb = len(bus)

    online_gens = [g for g in gen if g.status > 0]
    ng_on = len(online_gens)
    n_load = sum(1 for b in bus if b.pd != 0.0 or b.qd != 0.0)
    n_shunt = sum(1 for b in bus if b.gs != 0.0 or b.bs != 0.0)
    nbr_on = sum(1 for br in branch if br.status > 0)
    n_xfmr = sum(1 for br in branch if br.status > 0 and (br.ratio not in (0.0, 1.0) or br.shift != 0.0))

    p_cap = sum(g.pmax for g in online_gens)
    q_min_c = sum(g.qmin for g in online_gens)
    q_max_c = sum(g.qmax for g in online_gens)
    p_gen = sum(det["pg_bus"])
    q_gen = sum(det["qg_bus"])
    p_load = sum(b.pd for b in bus)
    q_load = sum(b.qd for b in bus)
    p_loss = sum(r[6] for r in det["br_flow"])
    q_loss = sum(r[7] for r in det["br_flow"])

    # 查找电压、相角与网损极值并打包关键统计指标
    min_v = min(range(nb), key=lambda i: vm[i])
    max_v = max(range(nb), key=lambda i: vm[i])
    min_a = min(range(nb), key=lambda i: va_deg[i])
    max_a = max(range(nb), key=lambda i: va_deg[i])
    max_pl = max(det["br_flow"], key=lambda r: r[6])
    max_ql = max(det["br_flow"], key=lambda r: r[7])

    stats = {
        "nb": nb, "ng": ng_on, "nbr": nbr_on,
        "p_gen": p_gen, "q_gen": q_gen, "p_load": p_load, "q_load": q_load,
        "p_loss": p_loss, "q_loss": q_loss,
        "v_min": vm[min_v], "v_min_bus": bus[min_v].id,
        "v_max": vm[max_v], "v_max_bus": bus[max_v].id,
    }

    # 拼接迭代收敛历程与 System Summary 摘要表
    it_lines = [" it    max P & Q mismatch (p.u.)", "----  ---------------------------"]
    for it, mis in res["history"]:
        it_lines.append(f"{it:3d}        {mis:10.3e}")
    status = "converged" if res["converged"] else "did NOT converge"
    q_cap_s = f"{q_min_c:.1f} to {q_max_c:.1f}"

    summary = "\n".join(it_lines) + f"""

Newton's method power flow (polar) {status} in {res['iters']} iterations ({res['runtime']:.4f} s).

================================================================================
|     System Summary                                                           |
================================================================================

How many?                How much?              P (MW)            Q (MVAr)
---------------------    -------------------  -------------  -----------------
Buses         {nb:6d}     Total Gen Capacity   {p_cap:11.1f}  {q_cap_s:>17s}
Generators    {ng_on:6d}     Generation (actual)  {p_gen:11.1f}  {q_gen:14.1f}
Loads         {n_load:6d}     Load                 {p_load:11.1f}  {q_load:14.1f}
Shunts        {n_shunt:6d}     Shunt (inj)          {det['p_shunt']:11.1f}  {det['q_shunt']:14.1f}
Branches      {nbr_on:6d}     Losses (I^2 * Z)     {p_loss:11.2f}  {q_loss:14.2f}
Transformers  {n_xfmr:6d}     Branch Charging (inj)       -  {det['q_chg']:14.1f}

                          Minimum                      Maximum
                 -------------------------  --------------------------------
Voltage Magnitude {vm[min_v]:7.3f} p.u. @ bus {bus[min_v].id:<6d}  {vm[max_v]:7.3f} p.u. @ bus {bus[max_v].id}
Voltage Angle     {va_deg[min_a]:7.2f} deg  @ bus {bus[min_a].id:<6d}  {va_deg[max_a]:7.2f} deg  @ bus {bus[max_a].id}
P Losses (I^2*R)             -              {max_pl[6]:7.2f} MW   @ line {max_pl[0]}-{max_pl[1]}
Q Losses (I^2*X)             -              {max_ql[7]:7.2f} MVAr @ line {max_ql[0]}-{max_ql[1]}"""

    # 拼接 Bus Data 逐节点电压与功率明细表
    lines = [
        "", "=" * 80,
        "|     Bus Data                                                                 |",
        "=" * 80,
        " Bus      Voltage          Generation             Load",
        "  #   Mag(pu) Ang(deg)   P (MW)   Q (MVAr)   P (MW)   Q (MVAr)",
        "----- ------- --------  --------  --------  --------  --------",
    ]
    for i, b in enumerate(bus):
        star = "*" if i in ref_set else " "
        pg_s = f"{det['pg_bus'][i]:8.2f}" if det["has_gen"][i] else "    -   "
        qg_s = f"{det['qg_bus'][i]:8.2f}" if det["has_gen"][i] else "    -   "
        pd_s = f"{b.pd:8.2f}" if (b.pd != 0.0 or b.qd != 0.0) else "    -   "
        qd_s = f"{b.qd:8.2f}" if (b.pd != 0.0 or b.qd != 0.0) else "    -   "
        lines.append(f"{b.id:5d} {vm[i]:7.3f} {va_deg[i]:7.3f}{star} {pg_s}  {qg_s}  {pd_s}  {qd_s}")
    lines.append("                        --------  --------  --------  --------")
    lines.append(f"               Total:   {p_gen:8.2f}  {q_gen:8.2f}  {p_load:8.2f}  {q_load:8.2f}")

    # 拼接 Branch Data 逐支路潮流与损耗明细表
    lines += [
        "", "=" * 80,
        "|     Branch Data                                                              |",
        "=" * 80,
        "Brnch   From   To    From Bus Injection   To Bus Injection     Loss (I^2 * Z)",
        "  #     Bus    Bus    P (MW)   Q (MVAr)   P (MW)   Q (MVAr)   P (MW)   Q (MVAr)",
        "-----  -----  -----  --------  --------  --------  --------  --------  --------",
    ]
    for idx, (f_id, t_id, pf, qf, pt, qt, pl, ql) in enumerate(det["br_flow"], 1):
        lines.append(f"{idx:5d}  {f_id:5d}  {t_id:5d}  {pf:8.2f}  {qf:8.2f}  {pt:8.2f}  {qt:8.2f}  {pl:8.3f}  {ql:8.2f}")
    lines.append("                                                             --------  --------")
    lines.append(f"                                                    Total:   {p_loss:8.3f}  {q_loss:8.2f}")

    return summary, summary + "\n" + "\n".join(lines), stats


# 保存完整报告并根据算例规模在终端输出全文或摘要
def print_and_save(data, br_y, res, out_file):
    summary, full_text, stats = build_report(data, br_y, res)
    with open(out_file, "w", encoding="utf-8") as f:
        f.write(full_text + "\n")

    if len(data["bus"]) <= 20:
        print(full_text)
    else:
        print(summary)
        print(f"完整节点与支路结果已保存到: {out_file}")
    return stats
