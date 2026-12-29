"""Draw closed ideal main-cycle T-s diagrams from verified IF97 state data.

The six feedwater-heating stages are omitted. These diagrams do not replace
the efficiencies obtained from the supplied operating heat rates.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
if (ROOT / "_deps").is_dir():
    if (ROOT / "_deps").exists():
    sys.path.insert(0, str(ROOT / "_deps"))

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from iapws import IAPWS97
from matplotlib import font_manager

from audit_panel_alignment import require_matplotlib_panel_alignment

FONT_FILE = Path("C:/Windows/Fonts/msyh.ttc")
if FONT_FILE.exists():
    font_manager.fontManager.addfont(str(FONT_FILE))
    FONT_NAME = font_manager.FontProperties(fname=str(FONT_FILE)).get_name()
else:
    FONT_NAME = "DejaVu Sans"

plt.rcParams.update({
    "font.family": "sans-serif",
    "font.sans-serif": [FONT_NAME, "DejaVu Sans"],
    "font.size": 9,
    "axes.labelsize": 10,
    "axes.titlesize": 12,
    "axes.linewidth": 0.8,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.unicode_minus": False,
    "xtick.labelsize": 9,
    "ytick.labelsize": 9,
    "pdf.fonttype": 42,
    "svg.fonttype": "none",
    "savefig.dpi": 600,
})

BLUE = "#176B91"
ORANGE = "#B1692D"
GRAY = "#A8ADB4"
OUT = ROOT / "figures"


def as_point(water: IAPWS97) -> tuple[float, float]:
    return water.s, water.T - 273.15


def path_at_constant_pressure(start, finish, n=160):
    """Use IF97 across liquid, coexistence, and vapor regions without splines."""
    assert abs(start["P_MPa"] - finish["P_MPa"]) < 1e-8
    enthalpies = np.linspace(start["h_kJ_kg"], finish["h_kJ_kg"], n)
    return np.asarray([
        as_point(IAPWS97(P=start["P_MPa"], h=float(h)))
        for h in enthalpies
    ])


def path_at_constant_entropy(start, finish, n=140):
    assert abs(start["s_kJ_kgK"] - finish["s_kJ_kgK"]) < 1e-7
    pressures = np.geomspace(start["P_MPa"], finish["P_MPa"], n)
    return np.asarray([
        as_point(IAPWS97(P=float(p), s=start["s_kJ_kgK"]))
        for p in pressures
    ])


def path_at_constant_enthalpy(start, finish, n=50):
    assert abs(start["h_kJ_kg"] - finish["h_kJ_kg"]) < 1e-7
    pressures = np.linspace(start["P_MPa"], finish["P_MPa"], n)
    return np.asarray([
        as_point(IAPWS97(P=float(p), h=start["h_kJ_kg"]))
        for p in pressures
    ])


def check_path_ends(path, start, finish):
    expected = np.asarray([
        [start["s_kJ_kgK"], start["T_C"]],
        [finish["s_kJ_kgK"], finish["T_C"]],
    ])
    np.testing.assert_allclose(path[[0, -1]], expected, atol=3e-5, rtol=0)
    assert np.isfinite(path).all()


def draw_curve(ax, path, *, color=BLUE, direction=True, fraction=0.55):
    ax.plot(path[:, 0], path[:, 1], color=color, linewidth=1.6, zorder=3)
    if direction:
        # Place an arrow using scaled path length, not raw array indices.
        scaled_delta = np.diff(path / np.array([1.0, 80.0]), axis=0)
        length = np.r_[0.0, np.cumsum(np.linalg.norm(scaled_delta, axis=1))]
        if length[-1] > 0:
            loc = int(np.searchsorted(length, fraction * length[-1]))
            span = max(2, len(path) // 30)
            lo, hi = max(0, loc - span), min(len(path) - 1, loc + span)
            ax.annotate("", xy=path[hi], xytext=path[lo],
                        arrowprops={"arrowstyle": "-|>", "color": color,
                                    "linewidth": 1.5, "mutation_scale": 10},
                        zorder=4)


def state_label(ax, number, state, offset=(7, 7), color=BLUE):
    x, y = state["s_kJ_kgK"], state["T_C"]
    ax.plot(x, y, "o", color=color, markersize=3.4, zorder=5)
    ax.annotate(number, xy=(x, y), xytext=offset, textcoords="offset points",
                ha="left" if offset[0] >= 0 else "right",
                va="bottom" if offset[1] >= 0 else "top",
                fontsize=9, color="#161B22", zorder=6)


def saturation_dome(ax):
    temperatures = np.linspace(273.16, 647.08, 300)
    liquid = np.asarray([as_point(IAPWS97(T=float(t), x=0)) for t in temperatures])
    vapor = np.asarray([as_point(IAPWS97(T=float(t), x=1)) for t in temperatures])
    ax.plot(liquid[:, 0], liquid[:, 1], color=GRAY, linestyle="--", linewidth=1.0, zorder=1)
    ax.plot(vapor[:, 0], vapor[:, 1], color=GRAY, linestyle="--", linewidth=1.0, zorder=1)
    ax.text(3.55, 210, "汽液两相区", color="#7A8088", fontsize=9,
            ha="center", va="center")


def make_figure(results, kind):
    is_reheat = kind == "reheat_40MW_with_drop"
    states = results["ideal_cycles"][kind]["states"]
    # Fixed physical size: 183 mm wide and 141 mm high.
    fig, ax = plt.subplots(figsize=(7.20472440945, 5.55118110236))
    fig.subplots_adjust(left=0.115, right=0.97, top=0.80, bottom=0.235)
    saturation_dome(ax)
    specs = [
        ("condensed_liquid", "pump_out", path_at_constant_entropy, BLUE, False),
        ("pump_out", "main_steam", path_at_constant_pressure, BLUE, True),
    ]
    if is_reheat:
        specs += [
            ("main_steam", "hp_out", path_at_constant_entropy, BLUE, True),
            ("hp_out", "cold_reheat", path_at_constant_enthalpy, ORANGE, False),
            ("cold_reheat", "hot_reheat", path_at_constant_pressure, ORANGE, True),
            ("hot_reheat", "turbine_out", path_at_constant_entropy, BLUE, True),
        ]
    else:
        specs += [("main_steam", "turbine_out", path_at_constant_entropy, BLUE, True)]
    specs += [("turbine_out", "condensed_liquid", path_at_constant_pressure, BLUE, True)]

    source_curves = []
    for start_key, end_key, build, color, direction in specs:
        start, finish = states[start_key], states[end_key]
        path = build(start, finish)
        check_path_ends(path, start, finish)
        draw_curve(ax, path, color=color, direction=direction)
        source_curves.append({"start": start_key, "end": end_key,
                              "s_kJ_kgK": path[:, 0].tolist(),
                              "T_C": path[:, 1].tolist()})

    np.testing.assert_allclose(
        [source_curves[-1]["s_kJ_kgK"][-1], source_curves[-1]["T_C"][-1]],
        [source_curves[0]["s_kJ_kgK"][0], source_curves[0]["T_C"][0]], atol=3e-5)

    state_label(ax, "1、2", states["condensed_liquid"], (-2, 14))
    state_label(ax, "3", states["main_steam"], (-9, 7))
    if is_reheat:
        state_label(ax, "4", states["hp_out"], (-8, 8))
        state_label(ax, "5", states["cold_reheat"], (7, -11), ORANGE)
        state_label(ax, "6", states["hot_reheat"], (7, 7), ORANGE)
        state_label(ax, "7", states["turbine_out"], (7, -2))
        title = "40 MW机组参数下的理想主循环"
        conditions = "主汽 13.73 MPa / 535 ℃；再热 2.12 MPa / 535 ℃；凝汽 8.5 kPa"
        line1 = "1→2 泵升压；2→3 锅炉吸热；3→4 高压段膨胀；4→5 等焓压降"
        line2 = "5→6 再热吸热；6→7 低压段膨胀；7→1 凝汽放热"
        filename = "ts_40mw"
    else:
        state_label(ax, "4", states["turbine_out"], (7, 9))
        title = "30 MW机组参数下的理想主循环"
        conditions = "主汽 9.8 MPa / 540 ℃；凝汽 8.5 kPa"
        line1 = "1→2 泵升压；2→3 锅炉吸热；3→4 汽轮机膨胀；4→1 凝汽放热"
        line2 = "1、2在本坐标下近乎重合；汽轮机及泵均采用等熵基准"
        filename = "ts_30mw"

    ax.set_xlim(0.0, 9.2)
    ax.set_ylim(0.0, 600.0)
    ax.set_xticks(np.arange(0, 10, 1))
    ax.set_yticks(np.arange(0, 601, 100))
    ax.set_xlabel("比熵 s [kJ/(kg·K)]", labelpad=7)
    ax.set_ylabel("温度 T (℃)", labelpad=7)
    ax.tick_params(direction="out", length=3, width=0.7)
    fig.text(0.115, 0.944, title, fontsize=12, weight="bold", va="top")
    fig.text(0.115, 0.894, "理想主循环示意，省略六级回热", fontsize=9.5, va="top")
    fig.text(0.115, 0.850, conditions, fontsize=8.5, color="#414751", va="top")
    fig.text(0.115, 0.115, line1, fontsize=8.2, va="top")
    fig.text(0.115, 0.078, line2, fontsize=8.2, va="top")
    fig.text(0.115, 0.035, "不用于替代实际热耗率效率；饱和穹顶与过程曲线采用IAPWS-IF97。",
             fontsize=8, color="#414751", va="top")

    fig.canvas.draw()
    require_matplotlib_panel_alignment(
        fig, json_out=str(OUT / f"{filename}.alignment.json"),
        overlay_svg=str(OUT / f"{filename}.alignment.svg"),
        tolerance_pt=1.5, gutter_tolerance_pt=1.5, strict=True,
    )
    fig.savefig(OUT / f"{filename}.svg")
    fig.savefig(OUT / f"{filename}.pdf")
    fig.savefig(OUT / f"{filename}.png", dpi=600)
    plt.close(fig)
    (OUT / f"{filename}.curve_data.json").write_text(
        json.dumps({"model": kind, "paths": source_curves}, ensure_ascii=False, indent=2),
        encoding="utf-8")
    print(f"Exported {filename}; path endpoints and cycle closure verified.")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    data = json.loads((ROOT / "thermo_results.json").read_text(encoding="utf-8"))
    for model in ["simple_30MW", "reheat_40MW_with_drop"]:
        make_figure(data, model)


if __name__ == "__main__":
    main()
