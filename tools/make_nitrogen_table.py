"""
make_nitrogen_table.py
---------------------------------------------------------------------------
Builds data/nitrogen_properties.mat, the real-gas nitrogen property table
used by the MATLAB model (model/n2Load.m and the n2From*.m lookups).

Run once from the repository root (needs Python 3, numpy, scipy, CoolProp):
    pip install CoolProp numpy scipy
    python tools/make_nitrogen_table.py

Normal model runs do NOT need Python. This script only exists so anyone can
see exactly where the table came from and regenerate or refine it.

WHERE THE NUMBERS COME FROM
  CoolProp (Bell et al., Ind. Eng. Chem. Res. 53(6), 2498-2508, 2014,
  doi:10.1021/ie4033999) evaluates nitrogen with the NIST reference equation
  of state of Span, Lemmon, Jacobsen, Wagner and Yokozeki,
  J. Phys. Chem. Ref. Data 29, 1361 (2000), doi:10.1063/1.1349047.
  That equation is the same one used by NIST REFPROP and the NIST Chemistry
  WebBook. Its stated uncertainty in density is about 0.02% for most gas
  states and up to about 0.5% near the critical point.

WHAT IS TABULATED
  Two rectangular tables, each on a grid that is UNIFORM in its two
  coordinates, so the MATLAB lookup is a simple bilinear interpolation:
    1. PH table: inputs log10(p [Pa]) and h [J/kg]       -> T, rho
    2. RU table: inputs log10(rho [kg/m^3]) and u [J/kg] -> T, p
  States given as (p, T) are found by inverting the PH table for h
  (model/n2FromPT.m). Pressure-enthalpy is the well-conditioned pair for
  dense, liquid-like nitrogen near LOX temperature; a (p, T) table with the
  same spacing was tried first and gave density errors up to 7% near the
  pseudo-critical line (about 125-140 K at 550 psia), so it was dropped.
  Energies use CoolProp's default nitrogen reference state (normal boiling
  point convention). Only DIFFERENCES of u and h enter the model, so the
  reference state does not change any result.
  States CoolProp cannot evaluate (below the melting line, outside the
  equation's range) are stored as NaN; the MATLAB lookup stops with an error
  if it lands on one, rather than silently extrapolating.

ACCURACY
  At the end, this script compares bilinear lookups against direct CoolProp
  calls at random points in the two regions the model uses (propellant-tank
  ullage and nitrogen bottle) and stores the error statistics in the file.
---------------------------------------------------------------------------
"""
import datetime
import numpy as np
import scipy.io
import CoolProp
from CoolProp.CoolProp import AbstractState
import CoolProp.CoolProp as CP

FLUID = 'Nitrogen'
AS = AbstractState('HEOS', FLUID)

# --- Grid definitions (edit here to refine the table) ----------------------
# Pressure 0.05-45 MPa covers vented tanks up to well above a 6,000 psig supply.
# Pressure 0.5-45 MPa (73-6,500 psia) covers propellant tanks up to well
# above a 6,000 psig supply cylinder. Standard-condition (1 atm) densities
# are computed with the ideal-gas law instead (Z = 0.9998 there).
LOG10P_MIN, LOG10P_MAX, N_P = np.log10(0.5e6), np.log10(45e6), 251   # ~1.8% steps
# 75 K is just above the melting line at 45 MPa (72.5 K); LOX is ~90 K.
T_MIN_K, T_MAX_K = 75.0, 400.0                       # valid temperature range
# (rho, u) table: bottle and warm-ullage gas states only (see n2FromRhoU.m).
LOG10RHO_MIN, LOG10RHO_MAX, N_RHO = np.log10(3.0), np.log10(600.0), 401
U_MIN, U_MAX, N_U = -100e3, 300e3, 801               # J/kg, CoolProp reference
# (p, h) table: the ullage energy balance is solved in pressure-enthalpy form.
H_MIN, H_MAX, N_H = -150e3, 420e3, 1901              # J/kg, 300 J/kg steps


def evaluate(inputs, a, b, outputs):
    """Return the requested outputs for one state, or NaNs if CoolProp fails."""
    try:
        AS.update(inputs, a, b)
        return [getattr(AS, name)() for name in outputs]
    except ValueError:
        return [np.nan] * len(outputs)


def build_ru():
    log10rho = np.linspace(LOG10RHO_MIN, LOG10RHO_MAX, N_RHO)
    u = np.linspace(U_MIN, U_MAX, N_U)
    T = np.full((N_RHO, N_U), np.nan); p = T.copy()
    for i, lr in enumerate(log10rho):
        r = 10.0 ** lr
        for j, uu in enumerate(u):
            T[i, j], p[i, j] = evaluate(CoolProp.DmassUmass_INPUTS, r, uu, ['T', 'p'])
    # Keep only states inside the PT table's temperature range.
    bad = (T < T_MIN_K) | (T > T_MAX_K)
    T[bad] = np.nan; p[bad] = np.nan
    return log10rho, u, T, p


def build_ph():
    log10p = np.linspace(LOG10P_MIN, LOG10P_MAX, N_P)
    h = np.linspace(H_MIN, H_MAX, N_H)
    T = np.full((N_P, N_H), np.nan); rho = T.copy()
    for i, lp in enumerate(log10p):
        p = 10.0 ** lp
        for j, hh in enumerate(h):
            T[i, j], rho[i, j] = evaluate(CoolProp.HmassP_INPUTS, hh, p, ['T', 'rhomass'])
    bad = (T < T_MIN_K) | (T > T_MAX_K)
    T[bad] = np.nan; rho[bad] = np.nan
    return log10p, h, T, rho


def bilinear(x_grid, y_grid, table, x, y):
    """Same arithmetic as model/n2Interpolate.m (uniform grids)."""
    dx = x_grid[1] - x_grid[0]; dy = y_grid[1] - y_grid[0]
    fx = (x - x_grid[0]) / dx; fy = (y - y_grid[0]) / dy
    i = int(np.clip(np.floor(fx), 0, len(x_grid) - 2)); j = int(np.clip(np.floor(fy), 0, len(y_grid) - 2))
    wx = fx - i; wy = fy - j
    return ((1 - wx) * (1 - wy) * table[i, j] + wx * (1 - wy) * table[i + 1, j]
            + (1 - wx) * wy * table[i, j + 1] + wx * wy * table[i + 1, j + 1])


def h_from_pT(lp_ph, h_ph, T_ph, p, T):
    """Same inversion as model/n2FromPT.m: bisection on h until T(p, h) = T."""
    lo, hi = h_ph[0], h_ph[-1]
    for _ in range(50):
        mid = 0.5 * (lo + hi)
        Tm = bilinear(lp_ph, h_ph, T_ph, np.log10(p), mid)
        if np.isnan(Tm) or Tm < T: lo = mid
        else: hi = mid
    return 0.5 * (lo + hi)


def accuracy_check(tables, n=4000, seed=1):
    """Errors of table lookups vs direct CoolProp calls in two regions."""
    rng = np.random.default_rng(seed)
    regions = {
        # Ullage: 500-700 psia (above N2's 493 psia critical pressure),
        # LOX temperature up to warm pressurant
        'ullage': (np.log10(500 * 6894.757), np.log10(700 * 6894.757), 90.0, 300.0),
        # Bottle: 600-4,700 psia, cold end of blowdown up to a hot fill
        'bottle': (np.log10(600 * 6894.757), np.log10(4700 * 6894.757), 150.0, 330.0),
    }
    lr_ru, u_ru, T_ru, p_ru, lp_ph, h_ph, T_ph, rho_ph = tables
    out = {}
    for name, (lp0, lp1, T0, T1) in regions.items():
        err = {'T_from_ph_K': [], 'rho_from_ph_rel': [], 'rho_from_pT_rel': [],
               'T_from_rhou_K': [], 'p_from_rhou_rel': []}
        for _ in range(n):
            p = 10 ** rng.uniform(lp0, lp1); T = rng.uniform(T0, T1)
            rho, u, h = evaluate(CoolProp.PT_INPUTS, p, T, ['rhomass', 'umass', 'hmass'])
            err['T_from_ph_K'].append(abs(bilinear(lp_ph, h_ph, T_ph, np.log10(p), h) - T))
            err['rho_from_ph_rel'].append(abs(bilinear(lp_ph, h_ph, rho_ph, np.log10(p), h) / rho - 1))
            h_inv = h_from_pT(lp_ph, h_ph, T_ph, p, T)
            err['rho_from_pT_rel'].append(abs(bilinear(lp_ph, h_ph, rho_ph, np.log10(p), h_inv) / rho - 1))
            if name == 'bottle' or T > 150.0:   # (rho,u) table is only used for gas states
                err['T_from_rhou_K'].append(abs(bilinear(lr_ru, u_ru, T_ru, np.log10(rho), u) - T))
                err['p_from_rhou_rel'].append(abs(bilinear(lr_ru, u_ru, p_ru, np.log10(rho), u) / p - 1))
        for k, v in err.items():
            v = np.array(v)
            out[f'{name}_{k}_mean'] = float(np.mean(v))
            out[f'{name}_{k}_p99'] = float(np.percentile(v, 99))
            out[f'{name}_{k}_max'] = float(np.max(v))
    return out


if __name__ == '__main__':
    print('Building RU table...'); lr_ru, u_ru, T_ru, p_ru = build_ru()
    print('Building PH table...'); lp_ph, h_ph, T_ph, rho_ph = build_ph()
    tables = (lr_ru, u_ru, T_ru, p_ru, lp_ph, h_ph, T_ph, rho_ph)
    print('Checking accuracy...'); acc = accuracy_check(tables)
    for k in sorted(acc):
        print(f'  {k:32s} {acc[k]:.3e}')
    meta = {
        'fluid': FLUID,
        'source': 'CoolProp ' + CoolProp.__version__ + ' (HEOS backend), NIST reference EOS: '
                  'Span, Lemmon, Jacobsen, Wagner and Yokozeki, J. Phys. Chem. Ref. Data 29, 1361 (2000)',
        'generated_utc': datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%d %H:%M UTC'),
        'generator': 'tools/make_nitrogen_table.py',
        'energy_reference': 'CoolProp default nitrogen reference state; only differences are used',
        'critical_temperature_K': CP.PropsSI('Tcrit', FLUID),
        'critical_pressure_Pa': CP.PropsSI('pcrit', FLUID),
        'gas_constant_JkgK': CP.PropsSI('gas_constant', FLUID) / CP.PropsSI('molar_mass', FLUID),
        'T_min_K': T_MIN_K, 'T_max_K': T_MAX_K,
    }
    s = lambda a: np.asarray(a, dtype=np.float32)   # single precision halves the file size
    scipy.io.savemat('data/nitrogen_properties.mat', {
        'meta': meta, 'accuracy': acc,
        'ru_log10rho': lr_ru, 'ru_u_jkg': u_ru, 'ru_T_K': s(T_ru), 'ru_p_pa': s(p_ru),
        'ph_log10p': lp_ph, 'ph_h_jkg': h_ph, 'ph_T_K': s(T_ph), 'ph_rho_kgm3': s(rho_ph),
    }, do_compression=True)
    print('Wrote data/nitrogen_properties.mat')
