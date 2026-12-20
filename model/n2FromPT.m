function [rho_kgm3, h_jkg, u_jkg] = n2FromPT(p_pa, T_K, G)
%{
---------------------------------------------------------------------------
n2FromPT
  Nitrogen density, specific enthalpy and specific internal energy from
  pressure and temperature.

  Used only to set up starting states: the filled bottle (fill pressure,
  fill temperature) and the pre-pressed ullages (lock-up pressure, starting
  ullage temperature), plus the standard-condition density for SCFM.

  Real-gas method: the table is organised by (p, h), so this function
  finds the enthalpy whose temperature equals T_K at pressure p_pa by
  bisection (temperature rises monotonically with enthalpy at fixed
  pressure), then reads density at that (p, h). Measured error of the
  resulting density: < 0.04% in the ullage and bottle regions, including
  the steep region near nitrogen's critical temperature (126.2 K).

  Below nitrogen's critical pressure (492.5 psia) a temperature equal to
  the boiling point is ambiguous (any mix of liquid and vapor has it).
  The model never asks for such a state; the starting states are all at
  tank or bottle pressure, well above the critical pressure.

Inputs:
  p_pa - [Pa] Absolute pressure
  T_K  - [K]  Temperature
  G    - [struct] Property model from n2Load()

Outputs:
  rho_kgm3 - [kg/m^3] Density
  h_jkg    - [J/kg]   Specific enthalpy
  u_jkg    - [J/kg]   Specific internal energy, u = h - p/rho
---------------------------------------------------------------------------
%}
if strcmp(G.model, 'ideal')
    rho_kgm3 = p_pa / (G.R_jkgk * T_K);
    h_jkg    = G.cp_jkgk * T_K;
    u_jkg    = G.cv_jkgk * T_K;
    return
end

% Bisection on enthalpy. 60 halvings of a ~570 kJ/kg bracket resolve h to
% better than 1e-12 J/kg, far below the table's own accuracy.
h_low  = G.ph_h_jkg(1);
h_high = G.ph_h_jkg(end);
x = log10(p_pa);
for k = 1:60
    h_mid = 0.5 * (h_low + h_high);
    try
        T_mid = n2Interpolate(G.ph_log10p, G.ph_h_jkg, G.ph_T_K, x, h_mid, 'T from p,h');
    catch
        T_mid = NaN;   % Below the valid table region (too cold): move up
    end
    if isnan(T_mid) || T_mid < T_K
        h_low = h_mid;
    else
        h_high = h_mid;
    end
end
h_jkg = 0.5 * (h_low + h_high);
[T_check, rho_kgm3] = n2FromPH(p_pa, h_jkg, G);
if abs(T_check - T_K) > 0.01
    error('FlightVehicle:PropertyRange', ...
        'Could not find a nitrogen state at %.4g Pa and %.2f K inside the property table.', p_pa, T_K);
end
u_jkg = h_jkg - p_pa / rho_kgm3;
end
