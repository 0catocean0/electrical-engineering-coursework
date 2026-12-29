"""Reproducible IF97 checks for the biomass power course design.

Actual heat-rate conversion, boundary heat estimates and idealized cycles
are intentionally reported separately. Pressures are absolute MPa.
"""
from __future__ import annotations

import csv
import importlib.metadata
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent
if (ROOT / "_deps").exists():
    sys.path.insert(0, str(ROOT / "_deps"))
from iapws import IAPWS97


def state(water: IAPWS97) -> dict:
    return {
        "P_MPa": water.P,
        "T_K": water.T,
        "T_C": water.T - 273.15,
        "h_kJ_kg": water.h,
        "s_kJ_kgK": water.s,
        "v_m3_kg": water.v,
        "x": water.x if water.region == 4 else None,
        "region": water.region,
        "phase": water.phase,
    }


def ideal_cycle(main_p: float, main_tc: float, reheat: bool = False,
                pressure_drop: bool = False) -> dict:
    pc = 0.0085
    cold = IAPWS97(P=pc, x=0)
    pump = IAPWS97(P=main_p, s=cold.s)
    main = IAPWS97(P=main_p, T=main_tc + 273.15)
    points = {"condensed_liquid": cold, "pump_out": pump, "main_steam": main}
    pump_work = pump.h - cold.h
    boiler_heat = main.h - pump.h
    if reheat:
        hp = IAPWS97(P=2.418, s=main.s)
        rh_pressure = 2.12 if pressure_drop else 2.418
        rh_cold = IAPWS97(P=rh_pressure, h=hp.h)
        rh_hot = IAPWS97(P=rh_pressure, T=535 + 273.15)
        exhaust = IAPWS97(P=pc, s=rh_hot.s)
        turbine_work = main.h - hp.h + rh_hot.h - exhaust.h
        reheat_heat = rh_hot.h - rh_cold.h
        points.update(hp_out=hp, cold_reheat=rh_cold, hot_reheat=rh_hot)
    else:
        exhaust = IAPWS97(P=pc, s=main.s)
        turbine_work = main.h - exhaust.h
        reheat_heat = 0.0
    points["turbine_out"] = exhaust
    heat_in = boiler_heat + reheat_heat
    heat_out = exhaust.h - cold.h
    net_work = turbine_work - pump_work
    residual = heat_in - heat_out - net_work
    assert abs(residual) < 1e-7
    assert 0.0 < net_work / heat_in < 1.0
    return {
        "model": "No regeneration; isentropic turbine and pump; no mechanical/electrical losses",
        "reheat_pressure_drop_model": "Adiabatic isenthalpic pressure drop from 2.418 to 2.12 MPa" if pressure_drop else "None",
        "states": {name: state(value) for name, value in points.items()},
        "boiler_heat_kJ_kg": boiler_heat,
        "reheat_heat_kJ_kg": reheat_heat,
        "heat_in_kJ_kg": heat_in,
        "heat_out_kJ_kg": heat_out,
        "turbine_work_kJ_kg": turbine_work,
        "pump_work_kJ_kg": pump_work,
        "net_work_kJ_kg": net_work,
        "thermal_efficiency": net_work / heat_in,
        "balance_residual_kJ_kg": residual,
    }


def main() -> None:
    # IF97 release, Region 1 check value: P=3 MPa and T=300 K.
    reference = IAPWS97(P=3, T=300)
    assert abs(reference.h - 115.331273) < 1e-6
    assert abs(reference.v - 0.00100215168) < 1e-11
    # IF97 release, Region 2 check value.
    reference2 = IAPWS97(P=0.0035, T=700)
    assert abs(reference2.h - 3335.68375) < 1e-5

    specs = {
        "30MW": dict(power_MW=30.0, heat_rate_kJ_kWh=9790.0,
                     steam_rate_kg_kWh=3.86, main_flow_t_h=116.0,
                     main_P_MPa=9.8, main_T_C=540.0, feedwater_T_C=215.0),
        "40MW": dict(power_MW=40.0, heat_rate_kJ_kWh=8892.0,
                     steam_rate_kg_kWh=3.202, main_flow_t_h=129.0,
                     main_P_MPa=13.73, main_T_C=535.0, feedwater_T_C=239.8,
                     hp_out_P_MPa=2.418, hp_out_T_C=326.8,
                     reheat_P_MPa=2.12, reheat_T_C=535.0, reheat_flow_t_h=107.6),
    }
    metrics = {}
    actual_points = {}
    estimates = {}
    for name, sp in specs.items():
        power_kw = sp["power_MW"] * 1000.0
        expected_flow = power_kw * sp["steam_rate_kg_kWh"] / 1000.0
        eta = 3600.0 / sp["heat_rate_kJ_kWh"]
        metrics[name] = {
            "efficiency_from_given_heat_rate": eta,
            "heat_input_at_rated_power_MW": sp["power_MW"] / eta,
            "flow_from_given_steam_rate_t_h": expected_flow,
            "steam_rate_from_flow_and_rated_power_kg_kWh": sp["main_flow_t_h"] * 1000.0 / power_kw,
            "flow_discrepancy_relative_to_steam_rate": sp["main_flow_t_h"] / expected_flow - 1.0,
            "power_from_flow_and_given_steam_rate_MW": sp["main_flow_t_h"] / sp["steam_rate_kg_kWh"],
        }
        main_steam = IAPWS97(P=sp["main_P_MPa"], T=sp["main_T_C"] + 273.15)
        feedwater = IAPWS97(P=sp["main_P_MPa"], T=sp["feedwater_T_C"] + 273.15)
        actual_points[name] = {"main_steam": state(main_steam), "feedwater_pressure_approximation": state(feedwater)}
        flow_kg_s = sp["main_flow_t_h"] / 3.6
        main_heat_mw = flow_kg_s * (main_steam.h - feedwater.h) / 1000.0
        reheat_heat_mw = 0.0
        if name == "40MW":
            hp = IAPWS97(P=sp["hp_out_P_MPa"], T=sp["hp_out_T_C"] + 273.15)
            rh = IAPWS97(P=sp["reheat_P_MPa"], T=sp["reheat_T_C"] + 273.15)
            actual_points[name].update(hp_out=state(hp), hot_reheat=state(rh))
            reheat_heat_mw = sp["reheat_flow_t_h"] / 3.6 * (rh.h - hp.h) / 1000.0
        total = main_heat_mw + reheat_heat_mw
        sensitivity = []
        for delta in [0.0, 1.0, 2.0, 3.0]:
            fw = IAPWS97(P=sp["main_P_MPa"] + delta, T=sp["feedwater_T_C"] + 273.15)
            qm = flow_kg_s * (main_steam.h - fw.h) / 1000.0
            sensitivity.append({"feedwater_pressure_MPa": fw.P, "feedwater_h_kJ_kg": fw.h,
                                "main_boiler_heat_MW": qm, "total_heat_MW": qm + reheat_heat_mw})
        estimates[name] = {
            "main_flow_kg_s": flow_kg_s,
            "main_boiler_heat_MW": main_heat_mw,
            "reheat_heat_MW": reheat_heat_mw,
            "total_heat_MW": total,
            "efficiency_from_endpoint_estimate": sp["power_MW"] / total,
            "difference_from_heat_rate_heat_input_MW": total - metrics[name]["heat_input_at_rated_power_MW"],
            "relative_difference_from_heat_rate_heat_input": total / metrics[name]["heat_input_at_rated_power_MW"] - 1.0,
            "feedwater_pressure_sensitivity": sensitivity,
        }
    eta30 = metrics["30MW"]["efficiency_from_given_heat_rate"]
    eta40 = metrics["40MW"]["efficiency_from_given_heat_rate"]
    common = {
        "efficiency_gain_percentage_points": (eta40 - eta30) * 100.0,
        "efficiency_relative_gain": eta40 / eta30 - 1.0,
        "heat_rate_relative_reduction": 1.0 - 8892.0 / 9790.0,
        "rated_power_relative_increase": 40.0 / 30.0 - 1.0,
        "main_flow_relative_increase": 129.0 / 116.0 - 1.0,
        "rated_heat_input_relative_increase": metrics["40MW"]["heat_input_at_rated_power_MW"] / metrics["30MW"]["heat_input_at_rated_power_MW"] - 1.0,
        "new_power_at_old_heat_input_MW": 30.0 * eta40 / eta30,
        "reheat_flow_fraction_of_main": 107.6 / 129.0,
        "main_minus_reheat_flow_t_h": 129.0 - 107.6,
        "reheat_system_pressure_difference_MPa": 2.418 - 2.12,
        "reheat_system_relative_pressure_difference": (2.418 - 2.12) / 2.418,
        "reheat_temperature_increase_C": 535.0 - 326.8,
        "actual_main_enthalpy_change_kJ_kg": actual_points["40MW"]["main_steam"]["h_kJ_kg"] - actual_points["30MW"]["main_steam"]["h_kJ_kg"],
        "main_enthalpy_change_raising_pressure_at_540C_kJ_kg": IAPWS97(P=13.73, T=813.15).h - actual_points["30MW"]["main_steam"]["h_kJ_kg"],
    }
    cond_liq = IAPWS97(P=0.0085, x=0)
    cond_vap = IAPWS97(P=0.0085, x=1)
    saturation = {"liquid": state(cond_liq), "vapor": state(cond_vap),
                  "temperature_difference_to_27C_water_C": cond_liq.T - 273.15 - 27,
                  "temperature_difference_to_33C_water_C": cond_liq.T - 273.15 - 33}
    ideal = {"simple_30MW": ideal_cycle(9.8, 540),
             "simple_40MW_parameters_counterfactual": ideal_cycle(13.73, 535),
             "reheat_40MW_with_drop": ideal_cycle(13.73, 535, True, True),
             "reheat_40MW_no_drop": ideal_cycle(13.73, 535, True, False)}
    hp_ideal_h = ideal["reheat_40MW_with_drop"]["states"]["hp_out"]["h_kJ_kg"]
    main_h = actual_points["40MW"]["main_steam"]["h_kJ_kg"]
    hp_actual_h = actual_points["40MW"]["hp_out"]["h_kJ_kg"]
    common["hp_isentropic_efficiency_from_given_endpoints"] = (main_h - hp_actual_h) / (main_h - hp_ideal_h)
    results = {"property_model": "IAPWS-IF97", "package_version": importlib.metadata.version("iapws"),
               "validation": {"region1_h_kJ_kg": reference.h, "region1_v_m3_kg": reference.v,
                              "region2_h_kJ_kg": reference2.h},
               "specifications": specs, "heat_rate_metrics": metrics, "comparison": common,
               "given_state_properties": actual_points, "condenser_saturation": saturation,
               "endpoint_heat_estimates": estimates, "ideal_cycles": ideal}
    (ROOT / "thermo_results.json").write_text(json.dumps(results, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    with (ROOT / "state_points.csv").open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=["group", "point", "P_MPa", "T_K", "T_C", "h_kJ_kg", "s_kJ_kgK", "v_m3_kg", "x", "region", "phase"])
        writer.writeheader()
        for group, points in actual_points.items():
            for name, value in points.items():
                writer.writerow({"group": "given_" + group, "point": name, **value})
        for group, value in ideal.items():
            for name, point in value["states"].items():
                writer.writerow({"group": "ideal_" + group, "point": name, **point})
        for name in ["liquid", "vapor"]:
            writer.writerow({"group": "condenser", "point": name, **saturation[name]})

    note = f"""# 热力学计算与适用边界

## 计算口径
采用 IAPWS-IF97，Python iapws {results['package_version']}。压力为绝对压力 MPa，温度输入 K、输出同时给 ℃，焓 kJ/kg，熵 kJ/(kg·K)。1 t/h = 1/3.6 kg/s。热耗率换算 η=3600/q，对应原给定热耗的系统边界；不能据此改称燃料到净供电效率。

## 直接由原表换算
- 30 MW 效率 {eta30:.8%}，40 MW 效率 {eta40:.8%}。
- 效率提高 {common['efficiency_gain_percentage_points']:.6f} 个百分点，相对提高 {common['efficiency_relative_gain']:.6%}；热耗降低 {common['heat_rate_relative_reduction']:.6%}。
- 额定出力对应同边界热输入 {metrics['30MW']['heat_input_at_rated_power_MW']:.6f} MW 和 {metrics['40MW']['heat_input_at_rated_power_MW']:.6f} MW，增加 {common['rated_heat_input_relative_increase']:.6%}。
- 若维持旧机组同边界热输入，按新效率出力约 {common['new_power_at_old_heat_input_MW']:.6f} MW。此算式用给定效率作比较，不代表部分负荷性能预测。
- 表给主汽流量 116/129 t/h 与热耗所用额定功率30/40 MW及汽耗率3.86/3.202并非完全一致，见JSON。尤其40 MW时由流量/功率得到3.225 kg/(kW·h)，不是3.202；应核对工况是否一致。

## 物性与再热吸热
- 30 MW 主汽焓 {actual_points['30MW']['main_steam']['h_kJ_kg']:.6f} kJ/kg，40 MW 主汽焓 {actual_points['40MW']['main_steam']['h_kJ_kg']:.6f} kJ/kg，变化 {common['actual_main_enthalpy_change_kJ_kg']:.6f} kJ/kg。
- 保持540 ℃仅升压9.8→13.73 MPa时，主汽焓变化 {common['main_enthalpy_change_raising_pressure_at_540C_kJ_kg']:.6f} kJ/kg，故“升压提高蒸汽初焓”的论断不成立。
- 40 MW 高压排汽焓 {actual_points['40MW']['hp_out']['h_kJ_kg']:.6f}，再热后焓 {actual_points['40MW']['hot_reheat']['h_kJ_kg']:.6f} kJ/kg；按107.6 t/h再热流量估算再热器向工质输入 {estimates['40MW']['reheat_heat_MW']:.6f} MW。

## 端点热量估算（不是完整热平衡）
- 先近似给水压力等于主蒸汽压力，30 MW 主锅炉吸热约 {estimates['30MW']['main_boiler_heat_MW']:.6f} MW；40 MW 主锅炉吸热约 {estimates['40MW']['main_boiler_heat_MW']:.6f} MW，再热吸热约 {estimates['40MW']['reheat_heat_MW']:.6f} MW，总和 {estimates['40MW']['total_heat_MW']:.6f} MW。
- 与“额定功率×热耗率”得到的热输入差额：30 MW为 {estimates['30MW']['difference_from_heat_rate_heat_input_MW']:.6f} MW，40 MW为 {estimates['40MW']['difference_from_heat_rate_heat_input_MW']:.6f} MW。端点估算约得效率 {estimates['30MW']['efficiency_from_endpoint_estimate']:.4%}/{estimates['40MW']['efficiency_from_endpoint_estimate']:.4%}，仅可作为数据相容性检查，主比较仍用原表热耗率换算。
- 原方案缺少给水实际压力、给水与主汽质量流量关系、排污、减温水、疏水、轴封/漏汽、抽汽及泵功、电功边界数据，不能靠调整给水压力使热平衡强行闭合。JSON包含主汽压力至其+3 MPa的给水压力敏感性。
- 再热流量仅为主汽流量的 {common['reheat_flow_fraction_of_main']:.5%}，差额21.4 t/h可能含高压抽汽等，不应直接称为漏汽。给定高压排汽到再热后0.298 MPa差压包含整个再热系统，不应无证据全部归于管道。

## 无回热理想化基准
计算简单 Rankine30 与再热Rankine40基准，均以1 kg主汽为基准，凝汽器出口饱和液、泵和汽轮机等熵，忽略机械/电损及其它压降，全部质量流过各段，不包含原方案2高加+1除氧+3低加的回热。
- 简单30理想化效率 {ideal['simple_30MW']['thermal_efficiency']:.6%}。
- 再热40含压降基准效率 {ideal['reheat_40MW_with_drop']['thermal_efficiency']:.6%}：高压段先等熵到2.418 MPa，再以等焓压降近似到2.12 MPa，再定压加热至535 ℃，然后等熵膨胀到0.0085 MPa。
- 再热40无压降基准效率 {ideal['reheat_40MW_no_drop']['thermal_efficiency']:.6%}：再热全程2.418 MPa。这个算例与前者再热压力不同，不能把差值作为单一部件实测损失。
- 作为分离参数影响的可选对照，在13.73 MPa/535 ℃下不再热的无回热理想循环效率 {ideal['simple_40MW_parameters_counterfactual']['thermal_efficiency']:.6%}、排汽干度 {ideal['simple_40MW_parameters_counterfactual']['states']['turbine_out']['x']:.6f}；含压降再热基准排汽干度 {ideal['reheat_40MW_with_drop']['states']['turbine_out']['x']:.6f}。这是反事实理想算例，不能证明原文所述另一台超高压30 MW机组的154 kJ/(kW·h)差额。
- 高压段等熵终温约 {ideal['reheat_40MW_with_drop']['states']['hp_out']['T_C']:.6f} ℃，明显区别于原表实际326.8 ℃。若仅按两端状态且假设绝热膨胀，反推高压段等熵效率约 {common['hp_isentropic_efficiency_from_given_endpoints']:.6%}；这不替代整机性能试验。
- 理想化基准既无回热又无实际损失，不可替代原方案实际机组效率，亦不能把其40 MW相对30 MW的差值全归于再热（主汽参数也不同）。图中状态点仅用于说明过程；实际高压排汽应单独标识，不能与理想等熵线混用。

## 凝汽器
0.0085 MPa对应饱和温度 {cond_liq.T - 273.15:.6f} ℃，与27/33 ℃冷却水的温差约 {saturation['temperature_difference_to_27C_water_C']:.3f}/{saturation['temperature_difference_to_33C_water_C']:.3f} ℃。若27/33 ℃为入口水温，这些是总可用温差而非凝汽器末端温差；缺出口水温、循环水量、UA，不能保证夏季仍维持此背压。

## 数值验证
IF97区域1标准点(P=3 MPa,T=300 K)：h={reference.h:.12f} kJ/kg，v={reference.v:.12f} m³/kg。区域2标准点(P=0.0035 MPa,T=700 K)：h={reference2.h:.12f} kJ/kg。两点通过断言；各理想循环Qin−Qout−Wnet闭合至1e−7 kJ/kg以内。
"""
    (ROOT / "calculation_notes.md").write_text(note, encoding="utf-8")
    print(json.dumps({"comparison": common, "heat_rate_metrics": metrics,
                      "endpoint_heat_estimates": estimates,
                      "ideal_efficiencies": {name: value["thermal_efficiency"] for name, value in ideal.items()}}, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
