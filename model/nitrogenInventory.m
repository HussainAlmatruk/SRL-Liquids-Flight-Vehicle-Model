function S = nitrogenInventory(S, P, G)
%{
---------------------------------------------------------------------------
nitrogenInventory
  Nitrogen onboard at launch. Needed for the liftoff mass (and so for TWR)
  without running the time-stepping pressurization model.

    Bottle at fill:  m_bottle = rho(p_fill, T_fill) * V_bottle
    Each ullage at ignition (pre-pressed to lock-up pressure):
                     m_ullage = rho(p_lockup, T_ullage,start) * f_ullage * V_tank

  If P.prepress_source = 'bottle', the ullage gas came out of the bottle,
  so the bottle holds less at ignition and the total onboard is just the
  original fill. If 'ground', the ullage gas is extra, from the ground panel.
  All of it stays onboard through burnout (it moves between bottle and
  tanks; the small part that dissolves into the LOX is not subtracted).
---------------------------------------------------------------------------
%}
rho_fill_kgm3 = n2FromPT(P.p_storage_pressurant_pa, P.pressurant_fill_temp_k, G);
S.n2.m_bottle_fill_kg = rho_fill_kgm3 * S.bottle.v_internal_m3;           % [kg]

rho_ull_ox_kgm3   = n2FromPT(P.p_regulator_lockup_pa, P.T_ullage_start_ox_k,   G);
rho_ull_fuel_kgm3 = n2FromPT(P.p_regulator_lockup_pa, P.T_ullage_start_fuel_k, G);
S.n2.m_ullage_ox_start_kg   = rho_ull_ox_kgm3   * P.ullage_fraction_ox   * S.ox.v_total_m3;   % [kg]
S.n2.m_ullage_fuel_start_kg = rho_ull_fuel_kgm3 * P.ullage_fraction_fuel * S.fuel.v_total_m3; % [kg]
m_prepress_kg = S.n2.m_ullage_ox_start_kg + S.n2.m_ullage_fuel_start_kg;

switch lower(P.prepress_source)
    case 'ground'
        S.n2.m_bottle_at_ignition_kg = S.n2.m_bottle_fill_kg;
        S.n2.m_onboard_kg            = S.n2.m_bottle_fill_kg + m_prepress_kg;
    case 'bottle'
        S.n2.m_bottle_at_ignition_kg = S.n2.m_bottle_fill_kg - m_prepress_kg;
        S.n2.m_onboard_kg            = S.n2.m_bottle_fill_kg;
    otherwise
        error('FlightVehicle:UnknownPrepress', 'P.prepress_source must be ''ground'' or ''bottle''.');
end
S.n2.m_prepress_kg = m_prepress_kg;
end
