function [T_K, rho_kgm3] = n2FromPH(p_pa, h_jkg, G)
%{
---------------------------------------------------------------------------
n2FromPH
  Nitrogen temperature and density from pressure and specific enthalpy.

  This is the lookup used most in the model:
    - Regulator outlet temperature: throttling keeps enthalpy constant,
      so the outlet state is (outlet pressure, bottle enthalpy).
    - Propellant-tank ullage: the energy balance is solved for the
      enthalpy that holds the tank at its set pressure.

  Pressure-enthalpy is used instead of pressure-temperature because
  density changes smoothly with enthalpy even where nitrogen behaves like
  a dense liquid (below ~126 K at tank pressure). Measured table error in
  the ullage and bottle regions: density < 0.004%, temperature < 0.002 K
  (see the accuracy struct stored in data/nitrogen_properties.mat).

Inputs:
  p_pa  - [Pa]   Absolute pressure
  h_jkg - [J/kg] Specific enthalpy (same reference as G)
  G     - [struct] Property model from n2Load()

Outputs:
  T_K      - [K]      Temperature
  rho_kgm3 - [kg/m^3] Density
---------------------------------------------------------------------------
%}
if strcmp(G.model, 'ideal')
    % Ideal gas: h = cp*T and p = rho*R*T
    T_K      = h_jkg / G.cp_jkgk;
    rho_kgm3 = p_pa / (G.R_jkgk * T_K);
    return
end
x = log10(p_pa);   % Table uses log10(pressure) so low and high pressures get equal relative resolution
T_K      = n2Interpolate(G.ph_log10p, G.ph_h_jkg, G.ph_T_K,      x, h_jkg, 'T from p,h');
rho_kgm3 = n2Interpolate(G.ph_log10p, G.ph_h_jkg, G.ph_rho_kgm3, x, h_jkg, 'rho from p,h');
end
