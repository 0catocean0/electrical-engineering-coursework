"""Reproducible switched power-stage and selector simulations, not IC macromodels.

Requires numpy/scipy/matplotlib. Run from any directory. No downloaded code.
Power stages: exact affine state transitions, CCM, manually calibrated fixed PWM.
Selector: solve_ivp with finite R/L, capacitors, resistor load, non-sinking supply.
"""
from pathlib import Path
import csv
import json

import numpy as np
from scipy.linalg import expm
from scipy.optimize import brentq
from scipy.integrate import solve_ivp
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

BASE = Path(__file__).resolve().parent
OUT = BASE / 'results'
OUT.mkdir(exist_ok=True)
plt.rcParams.update({'font.family': 'DejaVu Sans', 'font.size': 10,
                     'axes.spines.top': False, 'axes.spines.right': False})


def affine_matrix(mode, on, vin, inductance, cap, esr, load, dcr):
    """State [inductor A, ideal capacitor V, 1]. Constant drop + series R.
    ESR algebra: Vout = a*Vc + b*I_L when L feeds output.
    Assumptions: Vswitch=1.0V, Vdiode=0.5V, Ron=0.05ohm,
    Rdiode=0.03ohm, Rsource=0.08ohm. They are sensitivity inputs.
    """
    a = load / (load + esr)
    b = esr * a
    m = np.zeros((3, 3))
    if mode == 'boost' and on:
        m[0] = [-(dcr+0.08+0.05)/inductance, 0, (vin-1.0)/inductance]
        m[1, 1] = -1/(cap*(load+esr))
    else:
        r = dcr + (0.08+0.05 if on else 0.03)
        source = vin-1.0 if on else -0.5
        if mode == 'boost':
            r = dcr+0.08+0.03
            source = vin-0.5
        m[0] = [-(r+b)/inductance, -a/inductance, source/inductance]
        m[1] = [a/cap, -1/(cap*(load+esr)), 0]
    return m


def periodic(mode, vin, inductance, cap, esr, load, dcr, freq, duty, samples=97):
    mon = affine_matrix(mode, True, vin, inductance, cap, esr, load, dcr)
    moff = affine_matrix(mode, False, vin, inductance, cap, esr, load, dcr)
    eon = expm(mon*duty/freq)
    eoff = expm(moff*(1-duty)/freq)
    whole = eoff @ eon
    start = np.r_[np.linalg.solve(np.eye(2)-whole[:2, :2], whole[:2, 2]), 1.0]
    states, times, flags = [], [], []
    state = start.copy()
    time = 0.0
    for on, matrix, duration in ((True, mon, duty/freq), (False, moff, (1-duty)/freq)):
        # Include both sides of the switching discontinuity (especially ESR).
        for t in np.linspace(0, duration, samples):
            states.append(expm(matrix*t) @ state)
            times.append(time+t)
            flags.append(on)
        state = expm(matrix*duration) @ state
        time += duration
    states.append(state)
    times.append(time)
    flags.append(False)
    states, times, flags = np.array(states), np.array(times), np.array(flags)
    current = states[:, 0]
    a = load/(load+esr)
    voltage = a*states[:, 1] + a*esr*current
    if mode == 'boost':
        voltage[flags] = a*states[flags, 1]
    # Integrate each phase separately so an ESR step is not averaged across a gap.
    cycle_average = 0.0
    for on, matrix, duration in ((True, mon, duty/freq), (False, moff, (1-duty)/freq)):
        s0 = start if on else eon @ start
        ts = np.linspace(0, duration, 201)
        xs = np.array([expm(matrix*t) @ s0 for t in ts])
        vs = a*xs[:, 1]
        if mode == 'buck' or not on:
            vs += a*esr*xs[:, 0]
        cycle_average += np.trapezoid(vs, ts)*freq
    # No efficiency value: switching loss, IC supply and magnetic core losses absent.
    return cycle_average, times, voltage, current


def run_power():
    rows, waves = [], {}
    for mode, target, l0, c0, esr, dcr, f0, fmin in (
        ('buck', 16., 68e-6, 330e-6, 0.060, 0.080, 150e3, 110e3),
        ('boost', 28., 100e-6, 680e-6, 0.015, 0.060, 100e3, 75e3),
    ):
        for corner in ('nominal', 'LCf_low'):
            inductance, cap, freq = (l0, c0, f0) if corner == 'nominal' else (0.8*l0, 0.8*c0, fmin)
            for vin in (21.6, 24., 26.4):
                load = target/2
                args = (mode, vin, inductance, cap, esr, load, dcr, freq)
                duty = brentq(lambda d: periodic(*args, d)[0]-target, 0.01, 0.90, xtol=1e-9)
                mean, t, v, i = periodic(*args, duty)
                # Reject DCM results rather than permit an unphysical reverse diode current.
                if min(i) <= 0:
                    raise ValueError(f'CCM assumption failed: {mode} {corner} {vin}')
                rows.append(dict(mode=mode, corner=corner, vin_V=vin, duty=duty,
                                 mean_V=mean, ripple_mVpp=np.ptp(v)*1000,
                                 IL_min_A=min(i), IL_max_A=max(i), frequency_Hz=freq,
                                 L_H=inductance, C_F=cap, ESR_ohm=esr))
                key = f'{mode}_{corner}_{vin:g}'
                waves[key] = (t, v, i)
                np.savetxt(OUT/f'{key}.csv', np.c_[t,v,i], delimiter=',',
                           header='time_s,output_V,inductor_A', comments='')
    with (OUT/'power_summary.csv').open('w', newline='', encoding='utf-8') as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    fig, axs = plt.subplots(2, 2, figsize=(11, 6.8), layout='constrained')
    for n, mode in enumerate(('buck', 'boost')):
        for corner, color in (('nominal','#147d92'), ('LCf_low','#c5692a')):
            t,v,i = waves[f'{mode}_{corner}_24']
            axs[n,0].plot(t*1e6, (v-(16 if mode=='buck' else 28))*1000, color=color, label=corner)
            axs[n,1].plot(t*1e6,i, color=color, label=corner)
        axs[n,0].set_title(f'{mode.title()}: output ripple at 24 V, 2 A')
        axs[n,0].set_ylabel('Deviation (mV)')
        axs[n,1].set_title(f'{mode.title()}: inductor current')
        axs[n,1].set_ylabel('Current (A)')
        for ax in axs[n]:
            ax.set_xlabel('Time in one PWM period (us)')
            ax.grid(alpha=0.2)
            ax.legend(fontsize=8)
    fig.suptitle('Fixed-PWM power-stage simulation | NOT an LM2596 / LM2587 control model', fontsize=12)
    fig.savefig(OUT/'power_stage.png', dpi=180)
    plt.close(fig)
    return rows


def run_selector():
    """28 -> 16 V after a 100 us BBM gap; 330uF low rail has no sink.
    Rloop=0.11ohm = low-rail ESR .06 + load ESR .02 + switch/wire .03.
    Lwire=1uH. Source injects 0..3A only if its capacitor falls below16V.
    This is a hazard submodel; no chip feedback or output overvoltage model.
    """
    c16, resistance, inductance, gap = 330e-6, .11, 1e-6, 100e-6
    rows, waves = [], {}
    for capacitance in (10e-6, 100e-6, 1000e-6):
        for load in (14., 1e12):
            # During open interval: isolated load capacitor discharges through Rload.
            initial_load = 28*np.exp(-gap/(load*capacitance))
            def rhs(t, x):
                v16, vload, current = x
                source = np.clip((16-v16)/.1, 0, 3)
                # Load current is represented on the ideal capacitance node; ESR
                # is lumped in interconnect loop. Approximation stated in report.
                return [(current+source)/c16,
                        (-current-vload/load)/capacitance,
                        (vload-v16-resistance*current)/inductance]
            t = np.linspace(0, 1e-3, 10001)
            sol = solve_ivp(rhs, (0, t[-1]), [16,initial_load,0], t_eval=t,
                            method='LSODA', rtol=2e-9, atol=1e-10, max_step=.5e-6)
            if not sol.success:
                raise RuntimeError(sol.message)
            v16,vload,current = sol.y
            nol = load > 1e9
            label = 'no_load' if nol else '14ohm'
            key = f'{capacitance*1e6:g}uF_{label}'
            waves[key] = (t, v16, vload, current)
            # Signed transferred charge can be compared with no-load charge sharing.
            q = np.trapezoid(current, t)
            expected = (c16*16+capacitance*initial_load)/(c16+capacitance)
            final_error = abs(v16[-1]-expected) if nol else None
            rows.append(dict(load_cap_uF=capacitance*1e6, load=label, gap_us=100,
                             load_V_at_close=initial_load,
                             V16_cap_max_V=max(v16), backfeed_peak_A=max(current),
                             signed_charge_into_low_rail_C=q,
                             final_low_cap_V=v16[-1], charge_share_expected_V=expected,
                             no_load_charge_check_error_V=final_error))
            np.savetxt(OUT/f'selector_{key}.csv', np.c_[t,v16,vload,current],
                       delimiter=',', header='time_s,low_rail_cap_V,load_cap_V,backfeed_A', comments='')
    fig, axs = plt.subplots(1, 2, figsize=(11,4), layout='constrained')
    for cap,color in ((10,'#147d92'), (100,'#c5692a'), (1000,'#7b55a0')):
        t,v16,vl,i = waves[f'{cap}uF_no_load']
        axs[0].plot(t*1e6,v16,color=color,label=f'{cap} uF load cap')
        axs[1].plot(t*1e6,i,color=color,label=f'{cap} uF')
    axs[0].axhline(16.32,color='gray',ls='--',lw=1,label='16 V +2%')
    axs[0].set_ylabel('Low-rail capacitor voltage (V)')
    axs[1].set_ylabel('Backfeed into low rail (A)')
    for ax in axs:
        ax.set_xlabel('Time after contact closes (us)')
        ax.grid(alpha=.2)
        ax.legend(fontsize=8)
        ax.set_xlim(0,500)
    fig.suptitle('28 -> 16 V selector | unloaded capacitive load | Rloop=0.11 ohm, Lwire=1 uH', fontsize=11)
    fig.savefig(OUT/'selector_backfeed.png',dpi=180)
    plt.close(fig)
    return rows


def run_esr_sensitivity():
    rows = []
    for esr in (.015,.030,.050,.100):
        args = ('boost',21.6,80e-6,544e-6,esr,14.,.060,75e3)
        duty = brentq(lambda d: periodic(*args,d)[0]-28,.01,.9)
        mean,t,v,i = periodic(*args,duty)
        rows.append({'ESR_ohm':esr,'ripple_mVpp':float(np.ptp(v)*1000),
                     'inductor_peak_A':float(max(i)),'calibrated_duty':duty})
    return rows


def convergence_check():
    # Physical parameter sensitivity is distinct from numerical tolerance.
    m = np.array([[0., -1/68e-6], [1/330e-6, 0.]])
    x0 = np.array([2.,16.])
    x = expm(m*1e-3) @ x0
    e0 = .5*68e-6*x0[0]**2+.5*330e-6*x0[1]**2
    e1 = .5*68e-6*x[0]**2+.5*330e-6*x[1]**2
    result = {'lossless_LC_relative_energy_error': abs(e1-e0)/e0}
    # Check a frequency/L/C corner, double waveform sampling, and advance
    # 50 complete periods from the exact periodic state to check closure.
    for mode, vo, l, c, esr, dcr, f in (
        ('buck',16.,54.4e-6,264e-6,.06,.08,110e3),
        ('boost',28.,80e-6,544e-6,.015,.06,75e3),
    ):
        args = (mode,24.,l,c,esr,vo/2,dcr,f)
        duty = brentq(lambda d: periodic(*args,d)[0]-vo,.01,.9)
        low = periodic(*args,duty,97)
        high = periodic(*args,duty,193)
        result[f'{mode}_ripple_grid_relative_change'] = abs(np.ptp(high[2])-np.ptp(low[2]))/np.ptp(high[2])
        mon = affine_matrix(mode,True,24.,l,c,esr,vo/2,dcr)
        mof = affine_matrix(mode,False,24.,l,c,esr,vo/2,dcr)
        fmap = expm(mof*(1-duty)/f) @ expm(mon*duty/f)
        state = np.r_[np.linalg.solve(np.eye(2)-fmap[:2,:2],fmap[:2,2]),1.]
        initial = state.copy()
        for _ in range(50):
            state = fmap @ state
        result[f'{mode}_50_period_state_max_error'] = float(np.max(abs(state-initial)))
    # Analytically solvable RC charge-sharing baseline, with both supplies
    # disconnected and no load; compare solution, charge, and dissipated energy.
    c1,c2,r = 330e-6,100e-6,.11
    ceq = c1*c2/(c1+c2)
    vf = (c1*16+c2*28)/(c1+c2)
    t = np.linspace(0,20*r*ceq,10001)
    sol = solve_ivp(lambda t,x: [(x[1]-x[0])/(r*c1),-(x[1]-x[0])/(r*c2)],
                    (0,t[-1]),[16.,28.],t_eval=t,rtol=1e-10,atol=1e-11,max_step=r*ceq/50)
    analytic_v1 = vf-(vf-16)*np.exp(-t/(r*ceq))
    q = c1*sol.y[0]+c2*sol.y[1]
    dissipated = np.trapezoid(((sol.y[1]-sol.y[0])/r)**2*r,t)
    result['RC_max_voltage_error_V'] = float(max(abs(sol.y[0]-analytic_v1)))
    result['RC_relative_charge_error'] = float(max(abs(q-q[0]))/q[0])
    result['RC_relative_dissipation_error'] = float(abs(dissipated-.5*ceq*12**2)/(.5*ceq*12**2))
    return result


if __name__ == '__main__':
    result = {'model_status': 'numerical switched model, NOT vendor IC simulation',
              'power_stage': run_power(), 'selector': run_selector(),
              'boost_esr_sensitivity': run_esr_sensitivity(),
              'cross_check': convergence_check()}
    (OUT/'summary.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
    print(json.dumps(result,indent=2))
