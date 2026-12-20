function S = massBudget(S, P, C)
%{
---------------------------------------------------------------------------
massBudget
  Liftoff and burnout mass, liftoff thrust-to-weight ratio and ideal
  delta-V.

    m_liftoff = LOX tank + Jet-A tank + bottle + LOX + Jet-A
                + nitrogen onboard + misc/plumbing + added mass
    m_burnout = m_liftoff - (1 - f_res) * (m_LOX + m_Jet-A)
                (nitrogen stays onboard)
    TWR       = F_liftoff / (m_liftoff * g0)
    delta-V   = Isp * g0 * ln(m_liftoff / m_burnout)     (Tsiolkovsky, ideal)
---------------------------------------------------------------------------
%}
S.mass.lox_tank_kg      = S.ox.m_empty_kg;
S.mass.fuel_tank_kg     = S.fuel.m_empty_kg;
S.mass.n2_bottle_kg     = S.bottle.m_empty_kg;
S.mass.lox_kg           = S.m_ox_kg;
S.mass.fuel_kg          = S.m_fuel_kg;
S.mass.nitrogen_kg      = S.n2.m_onboard_kg;
S.mass.misc_plumbing_kg = P.m_misc_and_plumbing_kg;
S.mass.added_kg         = P.m_additional_dry_kg;

parts = struct2cell(S.mass);
S.m_total_kg = sum([parts{:}]);                                              % [kg] Liftoff
S.m_final_kg = S.m_total_kg - (1 - P.residual_fraction) * (S.m_ox_kg + S.m_fuel_kg); % [kg] Burnout
S.twr_ratio  = P.f_thrust_n / (S.m_total_kg * C.g_earth_ms2);               % [unitless]
S.delta_v_ms = P.i_sp_s * C.g_earth_ms2 * log(S.m_total_kg / S.m_final_kg); % [m/s]
end
