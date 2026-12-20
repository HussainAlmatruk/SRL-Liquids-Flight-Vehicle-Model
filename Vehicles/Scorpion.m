function P = Scorpion(C)
%{
---------------------------------------------------------------------------
Scorpion
  Returns a struct containing all vehicle design inputs for the Rattler
  vehicle with the Scorpion (400 psia) engine. This is the PRIMARY FILE TO
  EDIT when running trade studies or updating design values.

  RULES FOR THIS FILE
    - Only typed inputs live here. Anything calculated from these inputs
      (absolute pressures, engine thrust, bottle surface area, required
      tank pressures, ...) is calculated in model/deriveInputs.m, so the
      script and the UI can never disagree about a derived value.
    - Every input has units in its name and a comment with its source.
    - Inputs that are guesses or placeholders are also listed in
      P.placeholder_inputs at the bottom; the model prints that list at
      the start of every run so they cannot be forgotten.

Input:
  C - [struct] Constants from getConstants(), used for unit conversions

Output:
  P - [struct] All vehicle and design input parameters
---------------------------------------------------------------------------
%}

P.vehicle_title = 'Rattler / Scorpion 400 psia';

%% --- 1. Engine & Performance ---
% Source: "Scorpion 400 psi Engine", accessed 2026-10-12.
% https://docs.google.com/document/d/1X1Ep27Vtz4pJnIM1qgoESLY9VJB0ut85Zi6R2LwFUXU/edit
% CEA values below are IDEAL results at this operating point. If chamber
% pressure, mixture ratio, or nozzle geometry changes, rerun CEA first.
% Thrust and Isp are calculated in deriveEnginePerformance.m, not entered here.
P.p_chamber_pa          = 400 * C.PSI_TO_PA;     % [Pa absolute] Chamber pressure
P.m_dot_total_kgs       = 2.129;                 % [kg/s] Total LOX + Jet-A flow (constant during the burn)
P.o_f_ratio             = 2.3;                   % [unitless] Oxidizer/fuel mass ratio
P.d_nozzle_exit_m       = 92 * C.MM_TO_M;        % [m] Internal nozzle exit diameter
P.c_star_ms             = 1788.0;                % [m/s] CEA characteristic velocity
P.v_exit_ms             = 2645.6;                % [m/s] CEA physical exit velocity
P.p_exit_pa             = 1.0089 * C.BAR_TO_PA;  % [Pa absolute] CEA exit pressure
P.c_eff_vac_ideal_ms    = 2960.6;                % [m/s] CEA vacuum effective velocity
P.thrust_efficiency_ratio = 0.93^2;              % [unitless] PROVISIONAL two 7% losses (propulsion lead)
% The allowance scales NET thrust, matching the engine document's final
% example. It is not measured efficiency. Set to 1 for the ideal CEA case.
P.cea_chamber_pressure_pa = 400 * C.PSI_TO_PA;   % [Pa absolute] CEA source condition
P.cea_o_f_ratio           = 2.3;                 % [unitless] CEA source condition
P.cea_expansion_ratio     = 4.81616475;          % [unitless] CEA source condition
P.enforce_cea_match       = true;                % [logical] Stop if the engine point no longer matches the CEA inputs

% Launch-site ambient pressure. Used for liftoff thrust, TWR, the start of
% the flight simulation, and to turn gauge pressures (psig) into absolute.
% Source: team Assumptions sheet item 41 (FAR, ~2,000 ft, 94.1 kPa).
P.p_ambient_launch_pa   = 94100;                 % [Pa absolute] FAR launch site

%% --- 2. Burn Duration ---
% Burn time is a RESULT: the longest burn that satisfies every limit
% (pressurant supply, liftoff TWR, stack length). See solveBurnTime.m.
P.solve_burn_time        = true;   % [logical] true - solve the burn, false - use P.t_burn_s as typed
P.t_burn_max_s           = 20;     % [s] Upper end of the search (not a physical limit). Results that
                                   %     reach it are flagged. It also sets the length of the
                                   %     "run past the limit" what-if plot.
P.burn_time_tolerance_s  = 0.02;   % [s] The burn search stops when the answer is known to this resolution
P.t_burn_s               = NaN;    % [s] Filled by solveBurnTime (or typed when solve_burn_time = false)
P.run_past_limit_for_plots = true; % [logical] Also simulate tanks sized for t_burn_max_s with the
                                   %     limits switched off, to show what happens past the limit

%% --- 3. Feed Pressure Budget (required tank pressure) ---
% Required tank pressure = chamber + injector drop x uncertainty + feed losses + margin.
% Calculated in feedPressureBudget.m.
P.dp_injector_ox_pa      = 80 * C.PSI_TO_PA;  % [Pa] LOX injector drop
P.dp_injector_fuel_pa    = 82 * C.PSI_TO_PA;  % [Pa] Jet-A injector drop (pintle as drawn, engine report)
P.injector_dp_uncertainty_factor = (1/0.9)^2; % [unitless] Injector flowing 10% worse than designed (Cd 10% low)
                                              %            needs (1/0.9)^2 = 1.235x the drop at the same flow
P.dp_feed_ox_pa          = 14 * C.PSI_TO_PA;  % [Pa] LOX line, valve and fitting losses (estimated route)
P.dp_feed_fuel_pa        = 31 * C.PSI_TO_PA;  % [Pa] Jet-A line, valve and fitting losses (estimated route)
P.dp_tank_margin_pa      = 14 * C.PSI_TO_PA;  % [Pa] Margin for line-model and sensor error
P.p_meop_gauge_pa        = 640 * C.PSI_TO_PA; % [Pa gauge] Tank MEOP used in the calculated wall thickness

%% --- 4. Pressurant Regulator ---
% Regulator data (flow chart, droop law, supply pressure effect) lives in
% Regulators/<regulator_name>.m. To try another regulator, add a file there
% and change the name below; nothing else changes.
P.regulator_name     = 'AE873D';          % [text] File in Regulators/
P.regulator_model    = 'chart';           % [text] 'chart' - use the flow chart; 'ideal' - perfect regulator
P.p_regulator_lockup_gauge_pa = 594 * C.PSI_TO_PA; % [Pa gauge] Zero-flow outlet setting at the launch site
P.dp_check_valve_pa  = 2 * C.PSI_TO_PA;   % [Pa] Branch check-valve drop at flow
P.p_regulator_margin_pa = 0;              % [Pa] 'ideal' model only: extra bottle pressure required
                                          %      above the outlet before the burn is stopped

%% --- 5. Propellants & Pressurant ---
P.ox_density_kgm3       = 1141;   % [kg/m^3] Liquid oxygen at ~90 K, 1 atm
P.fuel_density_kgm3     = 820;    % [kg/m^3] Jet-A (spec range 775-840)
P.ox_temp_k             = 90.19;  % [K] LOX temperature (engine document inlet temperature)
P.fuel_temp_k           = 293;    % [K] Jet-A temperature (engine document inlet temperature)
P.residual_fraction     = 0.0;    % [unitless] Fraction of each load left in the tank at burnout (PLACEHOLDER)

P.gas_model             = 'real'; % [text] 'real' - NIST nitrogen table; 'ideal' - ideal gas (old V3 physics)
P.pressurant_molar_mass_kgmol = 0.0280134; % [kg/mol] Nitrogen (ideal-gas model and SCFM only)
P.cp_n2_jkgk            = 1040;   % [J/(kg*K)] Nitrogen cp, ideal-gas model only (cv = cp - R)

P.p_fill_ambient_pa     = 101325;            % [Pa absolute] Ambient where the bottle gauge pressure is read
P.p_storage_gauge_pa    = 4500 * C.PSI_TO_PA;% [Pa gauge] Bottle fill pressure (Scott service rating)
P.pressurant_fill_temp_k = 294;              % [K] Bottle gas temperature at launch (settled after fill)

% Standard conditions for SCFM (the regulator chart's flow unit)
P.standard_temperature_k = 20 + C.C_TO_K_OFFSET; % [K] 20 C
P.standard_pressure_pa   = 101325;               % [Pa] 1 atm

%% --- 6. Pre-Press and Start of Burn ---
% Before ignition both ullages are pressurized to the regulator lock-up
% pressure. The gas that does this either comes from the ground panel
% ('ground') or from the flight
% bottle ('bottle'). With 'bottle' that gas is taken out of the bottle
% before the burn starts. Either way it stays onboard and counts in mass.
P.prepress_source          = 'ground'; % [text] 'ground' or 'bottle'
P.T_ullage_start_ox_k      = 180;      % [K] Mean LOX-ullage gas temperature at ignition (assumed)
P.T_ullage_start_fuel_k    = 293;      % [K] Mean Jet-A-ullage gas temperature at ignition
P.T_wall_ullage_start_ox_k = 150;      % [K] LOX tank wall above the liquid at ignition (assumed)
P.T_wall_ullage_start_fuel_k = 293;    % [K] Jet-A tank wall above the liquid at ignition

%% --- 7. Ullage Heat and Mass Transfer ---
% The nominal coefficients are estimates. P.sensitivity_inputs gives the comparison values.
P.include_tank_wall_heat     = true;  % [logical] Heat exchange between ullage gas and exposed tank wall
P.n_wall_bands               = 20;    % [count] Axial wall bands per tank (each exposed as the level drops)
P.h_ullage_wall_ox_wm2k      = 150;   % [W/(m^2*K)] LOX ullage gas <-> exposed wall
P.h_ullage_surface_ox_wm2k   = 25;    % [W/(m^2*K)] LOX ullage gas <-> liquid surface (warm gas over cold
                                      %             liquid is stably layered, so this is low)
P.h_ullage_wall_fuel_wm2k    = 50;    % [W/(m^2*K)] Jet-A ullage gas <-> exposed wall
P.h_ullage_surface_fuel_wm2k = 25;    % [W/(m^2*K)] Jet-A ullage gas <-> liquid surface
P.lox_gas_dissolution_fraction = 0.10;% [fraction] Extra gas lost into the LOX (dissolution/condensation)
                                      %            as a fraction of the gas delivered. Literature source: NASA TM X-53165.

% Nitrogen bottle wall (lumped: one wall temperature)
P.h_wall_pressurant_wm2k = 50;    % [W/(m^2*K)] Bottle gas <-> bottle wall
P.c_wall_pressurant_jkgk = 896;   % [J/(kg*K)] Bottle wall specific heat (aluminum, room temperature)
P.dt_thermal_s           = 0.05;  % [s] Pressurization timestep. Going to 0.02 s moves the gas-limited
                                  %     burn by ~0.03 s (see tests/runModelTests.m) and is 2.5x slower

%% --- 8. Sensitivity Study (optional, see runSensitivity.m) ---
P.run_sensitivity = false;   % [logical] Script only: run the study after the main case
% One row per uncertain input: {field name, low value, high value}.
% Each value is run on its own with everything else at nominal.
P.sensitivity_inputs = { ...
    'h_ullage_wall_ox_wm2k',        50,   400;   % Natural-convection estimate range 125-420
    'h_ullage_surface_ox_wm2k',      5,   100;
    'T_ullage_start_ox_k',         150,   250;
    'lox_gas_dissolution_fraction', 0,    0.20;  % 0.20 = pessimistic case
    'h_wall_pressurant_wm2k',       20,   150};
% Multipliers applied to ALL FOUR ullage heat transfer coefficients at once
% (LOX wall, LOX surface, Jet-A wall, Jet-A surface); see runSensitivity.m
P.h_sweep_multipliers = [0.25, 0.5, 1, 2, 4];

%% --- 9. Nitrogen Bottle (COTS) ---
% Selected product: SCOTT 60 Min. 4500 PSI reconditioned cylinder.
% https://www.scbasalesco.com/product/scott-60-min-4500-psi-carbon-fiber-cylinder-reconditioned/
% Seller lists no part number or water capacity (valve sold separately).
% Use the 3M SCOTT 804723-01 assembly as a PROVISIONAL matching reference:
% https://multimedia.3m.com/mws/media/1575860O/air-cylinders-brochure.pdf
% "Specifications and Ordering information" table, CGA Threaded, Carbon-Wrapped:
% 550 in^3 water volume, 12.7 lb empty WITH valve, 19.2 lb full, 7.0 in OD.
% The team will use its own valve; the brochure valve mass is left in for now.
P.pressurant_tank_name        = 'SCOTT 60 Min 4500 psig (804723-01 reference)';
P.cots_tank_mass_kg           = 12.7 * C.LBM_TO_KG; % [kg] Empty assembly WITH valve
P.cots_tank_volume_m3         = 550 * C.IN_TO_M^3;  % [m^3] Water volume (9.013 L)
P.cots_tank_outer_diameter_m  = 6.9 * C.IN_TO_M;    % [m] Reference assembly OD
P.cots_tank_length_m          = 24.6 * C.IN_TO_M;   % [m] Reference length WITH valve
P.cots_tank_wall_thickness_m  = 0.012;              % [m] ESTIMATE, thermal-area only (not a strength value)
P.cots_tank_valve_mass_kg     = 0.6;                % [kg] ESTIMATE, subtracted to get wall thermal mass

%% --- 10. Vehicle Geometry & Stack ---
% The propellant tanks ARE the airframe (structural tanks), so the tank
% outer diameter equals the vehicle outer diameter. Wall and clearance are
% zero on purpose, not placeholders.
P.d_vehicle_outer_m = 8 * C.IN_TO_M;  % [m] Vehicle outer diameter
P.wall_thickness_m  = 0;              % [m] Separate airframe wall (none: structural tanks)
P.inner_clearance_m = 0;              % [m] Tank-to-airframe clearance (none: structural tanks)

% Stack from bottom to top. Lengths are team estimates (Assumptions sheet
% item 9); tank lengths are calculated.
P.l_engine_m       = 13 * C.IN_TO_M;  % [m] Engine
P.gap_engine_lox_m = 10 * C.IN_TO_M;  % [m] Engine bay between engine and LOX tank
P.gap_lox_fuel_m   = 6 * C.IN_TO_M;   % [m] LOX-to-Jet-A intertank
P.gap_fuel_pres_m  = 12 * C.IN_TO_M;  % [m] Jet-A-to-nitrogen intertank
P.l_avionics_bay_m = 12 * C.IN_TO_M;  % [m] Avionics bay above the nitrogen bottle
P.l_recovery_bay_m = 6 * C.IN_TO_M;   % [m] Recovery bay above avionics
P.l_nose_cone_m    = 30 * C.IN_TO_M;  % [m] Nose cone

% Requirement: the transported stack must be at most 150 in. The team's
% current reading (Assumptions sheet item 8) is "up to the nose cone",
% so everything except the nose cone counts. Edit the list to change that.
P.l_stack_max_m = 150 * C.IN_TO_M;    % [m] Stack length limit
P.stack_sections_in_limit = {'Engine', 'Engine bay', 'LOX tank', 'LOX-Jet-A gap', ...
    'Jet-A tank', 'Jet-A-N2 gap', 'N2 bottle', 'Avionics bay', 'Recovery bay'};

%% --- 11. Tank Construction ---
% Basic domed tanks (cylinder + two 2:1 ellipsoidal heads). The detailed
% dome-and-plate tank design and its mass live in the structures sheet;
% type that mass into the override fields to use it here.
P.prescribe_t             = true;              % [logical] true - use the wall thicknesses below
P.t_cyl_ox_prescribed_m   = 0.125 * C.IN_TO_M; % [m] LOX tank wall (team baseline: 1/8 in 6061)
P.t_cyl_fuel_prescribed_m = 0.125 * C.IN_TO_M; % [m] Jet-A tank wall (team baseline: 1/8 in aluminum)
P.m_empty_ox_tank_override_kg   = NaN;         % [kg] NaN - calculate from geometry; a number - use it
P.m_empty_fuel_tank_override_kg = NaN;         % [kg] NaN - calculate from geometry; a number - use it

P.material_density_ox_kgm3   = 2700;     % [kg/m^3] 6061 aluminum
P.material_density_fuel_kgm3 = 2700;     % [kg/m^3] 6061 aluminum (team baseline for now)
% Used only when prescribe_t = false (ASME hoop formula on MEOP):
P.material_allowable_stress_ox_pa   = 2.76e8; % [Pa] 6061-T6 parent metal (40 ksi); NOT the welded value
P.material_allowable_stress_fuel_pa = 2.76e8; % [Pa]
P.safety_factor              = 1.5;     % [unitless]
P.joint_efficiency_ox_tank   = 0.8;     % [unitless] PLACEHOLDER
P.joint_efficiency_fuel_tank = 0.8;     % [unitless] PLACEHOLDER
P.corrosion_allowance_m      = 0.0002;  % [m]

P.ullage_fraction_ox   = 0.05;   % [unitless] Initial gas fraction of the LOX tank volume
P.ullage_fraction_fuel = 0.001;  % [unitless] Initial gas fraction of the Jet-A tank volume (PLACEHOLDER)

%% --- 12. Mass ---
% Everything except the two propellant tanks, the propellants, the
% nitrogen bottle and the nitrogen gas: engine, bays, valves, plumbing,
% fins, avionics, recovery, nose cone. Source: team mass workbook
% "Total Mass and CG Calcs - Rattler" (2026-11-20), sheet Welded, sum of
% the fixed lines (50.434 kg) minus the N2 bottle line (5.761 kg).
% A full itemized mass and CG model is planned separately.
P.m_misc_and_plumbing_kg = 44.673;  % [kg] ESTIMATE from the team workbook
P.m_additional_dry_kg    = 0;       % [kg] Extra hardware/payload for mass studies (added once)

%% --- 13. Design Limits ---
P.twr_minimum_ratio = 5;   % [ratio] Liftoff thrust-to-weight (Flight Vehicle Requirements)

%% --- 14. Flight Simulation ---
P.dt_flight_s     = 0.01;            % [s] RK4 timestep
P.t_flight_max_s  = 300;             % [s] Maximum flight time simulated
P.l_launch_tower_m = 30 * C.FT_TO_M; % [m] Launch tower length (team tower, ~30 ft)
% PLACEHOLDER: four-inch RASAero coefficients applied to the eight-inch
% reference area. Apogee is provisional until Scorpion aero data exists.
P.aero_data_file  = '4in_RASAero_CD_data.CSV'; % [text] File at the repository root

%% --- 15. Outputs ---
P.writedata     = true;            % [logical] Write the Excel workbook
P.writefilename = 'Outputs.xlsx';  % [text] Prefixed with the vehicle name in Outputs/

%% --- 16. Placeholder List (printed at the start of every run) ---
% {field, why it is a placeholder}. Remove a row once the value is sourced.
P.placeholder_inputs = { ...
    'residual_fraction',            'No residual estimate yet (0 = everything is burned)';
    'ullage_fraction_fuel',         'Assumed initial gas fraction in the Jet-A tank';
    'thrust_efficiency_ratio',      'Two 7% losses from the propulsion lead, no source';
    'T_ullage_start_ox_k',          'Assumed initial gas temperature after pre-press and hold';
    'T_wall_ullage_start_ox_k',     'Model setting; depends on chill-down and hold';
    'h_ullage_wall_ox_wm2k',        'Estimated heat transfer between the gas and the wall';
    'h_ullage_surface_ox_wm2k',     'Estimated heat transfer between the gas and the liquid surface';
    'lox_gas_dissolution_fraction', 'Literature estimate for nitrogen uptake by liquid oxygen';
    'cots_tank_wall_thickness_m',   'Estimate for bottle heat-transfer area';
    'cots_tank_valve_mass_kg',      'Estimate; team will use its own valve';
    'm_misc_and_plumbing_kg',       'Team mass workbook estimate (Nov 20)';
    'aero_data_file',               'Four-inch RASAero data on an eight-inch body'};

end
