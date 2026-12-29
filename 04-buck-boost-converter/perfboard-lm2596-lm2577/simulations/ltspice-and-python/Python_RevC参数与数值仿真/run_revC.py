"""Rev C prototype-release sizing: LM2596 + LM2577, regulated 24V input.
Numerical CCM stage screen and datasheet compensation bounds, NOT IC loop QA.
"""
import csv
import json
from pathlib import Path
import numpy as np
from scipy.optimize import brentq
from run_numerical import periodic

out=Path(__file__).resolve().parent/'results_revC'
out.mkdir(exist_ok=True)
rows=[]
for mode,vo,ncaps,f0,fmin in (
    ('buck',16.,1,150e3,110e3),('boost',28.,2,52e3,42e3),
):
    for corner in ('nominal','LCf_low'):
        fac=1. if corner=='nominal' else .8
        for vin in (23.,24.,25.):
            args=(mode,vin,220e-6*fac,470e-6*ncaps*fac,.030/ncaps,vo/2,.060,
                  f0 if corner=='nominal' else fmin)
            duty=brentq(lambda d:periodic(*args,d)[0]-vo,.01,.9)
            mean,t,v,i=periodic(*args,duty)
            assert min(i)>0
            rows.append(dict(mode=mode,corner=corner,vin_V=vin,duty=duty,
                             IL_min_A=float(min(i)),IL_peak_A=float(max(i)),
                             ripple_mVpp=float(np.ptp(v)*1000),calibrated_mean_V=mean))
            np.savetxt(out/f'{mode}_{corner}_{vin:g}.csv',np.c_[t,v,i],delimiter=',',
                       header='time_s,output_V,inductor_A',comments='')

# LM2577 official Eq8-10. Include stated L/C and RC tolerances.
vin_min,vo,io,l_max=23.,28.,2.,264e-6
rc_nom=2000.
rc_min,rc_max=.99*rc_nom,1.01*rc_nom
cout_min,cout_max=752e-6,1128e-6
rc_bound=min(3000.,750*io*vo**2/vin_min**2)
c_bound_1=.19*l_max*rc_max*io/(vin_min*vo)
c_bound_2=vin_min*rc_max*(vin_min+3.74e5*l_max)/(487800*vo**3)
cc_bound=max(.22e-6,58.5*vo**2*cout_max/(rc_min**2*vin_min))
comp=dict(RC_max_allowed_ohm=rc_bound,RC_selected_max_ohm=rc_max,
          Cout_min_required_F=max(c_bound_1,c_bound_2),Cout_actual_min_F=cout_min,
          CC_min_required_F=cc_bound,CC_selected_nominal_F=1e-6,
          CC_selected_min_F=.9e-6)
assert rc_max<rc_bound and cout_min>max(c_bound_1,c_bound_2) and .9e-6>cc_bound
result={'status':'prototype release sizing only; closed-loop, transient and hardware pending',
        'input_basis':'regulated 24V bench supply; 23/24/25V sensitivity, not a verified input range',
        'rows':rows,'LM2577_compensation_bounds':comp}
(out/'summary.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
with (out/'summary.csv').open('w',newline='',encoding='utf-8') as f:
    writer=csv.DictWriter(f,fieldnames=rows[0].keys())
    writer.writeheader();writer.writerows(rows)
print(json.dumps(result,indent=2))
