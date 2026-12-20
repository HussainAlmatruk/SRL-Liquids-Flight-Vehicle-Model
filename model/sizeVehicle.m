function S = sizeVehicle(P, C, G)
%{
---------------------------------------------------------------------------
sizeVehicle
  Sizes the vehicle for the burn duration in P.t_burn_s. Everything here
  is algebra (no time stepping), so it is cheap enough to call many times
  while searching for the burn time. Read the five stages in order:

    1. propellantLoads   - flows, loaded masses and liquid volumes
    2. tankGeometry      - LOX and Jet-A tank volume, length, wall, mass
    3. (inline)          - nitrogen bottle from its spec sheet
    4. nitrogenInventory - nitrogen in the bottle and in the pre-pressed ullages
    5. stackLayout       - every vehicle section, bottom to top, and the length check
    6. massBudget        - liftoff and burnout mass, TWR, ideal delta-V

Inputs:
  P - [struct] Inputs (P.t_burn_s must be set)
  C - [struct] Constants
  G - [struct] Nitrogen property model from n2Load()

Output:
  S - [struct] All sizing results (fields named with units)
---------------------------------------------------------------------------
%}
validateattributes(P.t_burn_s, {'numeric'}, {'scalar','real','finite','positive'}, '', 't_burn_s');
S.t_burn_s = P.t_burn_s;

%% 1. Propellant flows, masses and volumes
S = propellantLoads(S, P);

%% 2. Propellant tanks (basic domed tanks)
S.ox   = tankGeometry(S.v_ox_m3,   P.ullage_fraction_ox,   P.t_cyl_ox_prescribed_m, ...
                      P.material_density_ox_kgm3,   P.material_allowable_stress_ox_pa, ...
                      P.joint_efficiency_ox_tank,   P.m_empty_ox_tank_override_kg,   P);
S.fuel = tankGeometry(S.v_fuel_m3, P.ullage_fraction_fuel, P.t_cyl_fuel_prescribed_m, ...
                      P.material_density_fuel_kgm3, P.material_allowable_stress_fuel_pa, ...
                      P.joint_efficiency_fuel_tank, P.m_empty_fuel_tank_override_kg, P);

%% 3. Nitrogen bottle (purchased cylinder; values straight from its spec sheet)
S.bottle.name           = P.pressurant_tank_name;
S.bottle.v_internal_m3  = P.cots_tank_volume_m3;          % [m^3]
S.bottle.d_outer_m      = P.cots_tank_outer_diameter_m;   % [m]
S.bottle.d_inner_m      = P.cots_tank_inner_diameter_m;   % [m] Estimated
S.bottle.t_wall_m       = P.cots_tank_wall_thickness_m;   % [m] Estimated
S.bottle.l_total_m      = P.cots_tank_length_m;           % [m] Including valve
S.bottle.m_empty_kg     = P.cots_tank_mass_kg;            % [kg] Including valve
S.bottle.internal_area_m2 = P.cots_tank_internal_area_m2; % [m^2] Estimated
if S.bottle.d_outer_m > P.d_tank_outer_m
    error('FlightVehicle:TankFit', 'The nitrogen bottle is wider than the airframe.');
end

%% 4. Nitrogen loaded onboard
S = nitrogenInventory(S, P, G);

%% 5. Vehicle stack and length limit
S = stackLayout(S, P);

%% 6. Mass budget and static performance
S = massBudget(S, P, C);
end
