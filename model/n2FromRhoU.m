function [T_K, p_pa] = n2FromRhoU(rho_kgm3, u_jkg, G)
%{
---------------------------------------------------------------------------
n2FromRhoU
  Nitrogen temperature and pressure from density and specific internal
  energy.

  Used where the gas fills a FIXED volume and its mass and energy are
  known, but its pressure is the unknown:
    - The nitrogen bottle (fixed volume, losing mass and energy).
    - A propellant-tank ullage on a step when no gas flows in (the gas is
      already at or above the regulated pressure).

  The table covers gas-like states only (density 3-600 kg/m^3), which is
  every bottle state and every warm ullage state. Measured table error in
  those regions: pressure < 0.06%, temperature < 0.01 K for T >= 170 K.
  Dense, liquid-like states are deliberately not looked up this way:
  there a tiny density change means a huge pressure change, so pressure
  from (rho, u) is badly conditioned. The ullage model uses n2FromPH there.

Inputs:
  rho_kgm3 - [kg/m^3] Density
  u_jkg    - [J/kg]   Specific internal energy (same reference as G)
  G        - [struct] Property model from n2Load()

Outputs:
  T_K  - [K]  Temperature
  p_pa - [Pa] Absolute pressure
---------------------------------------------------------------------------
%}
if strcmp(G.model, 'ideal')
    % Ideal gas: u = cv*T and p = rho*R*T
    T_K  = u_jkg / G.cv_jkgk;
    p_pa = rho_kgm3 * G.R_jkgk * T_K;
    return
end
x = log10(rho_kgm3);
T_K  = n2Interpolate(G.ru_log10rho, G.ru_u_jkg, G.ru_T_K,  x, u_jkg, 'T from rho,u');
p_pa = n2Interpolate(G.ru_log10rho, G.ru_u_jkg, G.ru_p_pa, x, u_jkg, 'p from rho,u');
end
