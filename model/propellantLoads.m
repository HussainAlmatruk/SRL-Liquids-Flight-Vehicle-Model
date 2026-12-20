function S = propellantLoads(S, P)
%{
---------------------------------------------------------------------------
propellantLoads
  Propellant flows, loaded masses and liquid volumes for burn S.t_burn_s.

  Equations:
    Split of the total flow by mixture ratio O/F:
        mdot_ox   = mdot * (O/F) / (1 + O/F)
        mdot_fuel = mdot / (1 + O/F)
    Loaded mass. The engine consumes mdot*t; a fraction f_res is left in
    the tank at burnout, so the load must be larger:
        m_loaded = mdot_i * t_burn / (1 - f_res)
    Liquid volume: V = m / rho

  Assumption: constant engine flow for the whole burn (the regulator holds
  tank pressure within its droop limit, so the flow change is small).
---------------------------------------------------------------------------
%}
S.m_dot_total_kgs = P.m_dot_total_kgs;                               % [kg/s]
S.m_dot_ox_kgs    = P.m_dot_total_kgs * P.o_f_ratio / (1 + P.o_f_ratio); % [kg/s]
S.m_dot_fuel_kgs  = P.m_dot_total_kgs / (1 + P.o_f_ratio);           % [kg/s]

S.m_ox_kg   = S.m_dot_ox_kgs   * S.t_burn_s / (1 - P.residual_fraction); % [kg] Loaded LOX
S.m_fuel_kg = S.m_dot_fuel_kgs * S.t_burn_s / (1 - P.residual_fraction); % [kg] Loaded Jet-A

S.v_ox_m3   = S.m_ox_kg   / P.ox_density_kgm3;    % [m^3] Liquid LOX
S.v_fuel_m3 = S.m_fuel_kg / P.fuel_density_kgm3;  % [m^3] Liquid Jet-A
end
