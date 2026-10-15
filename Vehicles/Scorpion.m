function P = Scorpion(C)
%{
---------------------------------------------------------------------------
Scorpion
  Returns a struct containing all vehicle design inputs and parameters.
  This is the PRIMARY FILE TO EDIT when running trade studies or updating
  design values. Physical constants and unit conversions are not defined
  here — they live in getConstants.m and are passed in as the struct C.

  To use a value from this struct in a calculation:
      P.f_thrust_n, P.i_sp_s, P.d_tank_outer_m, etc.

Input:
  C - [struct] Constants struct from getConstants(), needed for unit
               conversions within input definitions (e.g. lbf to N)

Output:
  P - [struct] Struct containing all vehicle and design input parameters
---------------------------------------------------------------------------
%}

% --- 1.1 Engine & Performance ---
% Source: "Scorpion 400 psi Engine", accessed 2026-10-12.
% https://docs.google.com/document/d/1X1Ep27Vtz4pJnIM1qgoESLY9VJB0ut85Zi6R2LwFUXU/edit
% CEA values below are IDEAL results at this operating point. If chamber
% pressure, mixture ratio, or nozzle geometry changes, rerun CEA first.
% Thrust and Isp are calculated in getInputs.m, not entered here.
P.p_chamber_pa          = 400 * C.PSI_TO_PA; % [Pa absolute] Chamber pressure
P.m_dot_total_kgs       = 2.129;             % [kg/s] Total LOX + Jet-A flow
P.o_f_ratio             = 2.3;               % [unitless] Oxidizer/fuel mass ratio
P.d_nozzle_exit_m       = 92 * C.MM_TO_M;     % [m] Internal nozzle exit diameter
P.c_star_ms             = 1788.0;            % [m/s] CEA characteristic velocity
P.v_exit_ms             = 2645.6;            % [m/s] CEA physical exit velocity
P.p_exit_pa             = 1.0089 * C.BAR_TO_PA; % [Pa absolute] CEA exit pressure
P.c_eff_vac_ideal_ms    = 2960.6;            % [m/s] CEA vacuum effective velocity
P.p_ambient_reference_pa = 84321;            % [Pa absolute] Reference launch ambient
P.thrust_efficiency_ratio = 0.93^2;          % [unitless] PROVISIONAL two 7% losses
% The allowance scales NET thrust, matching the document's final example.
% It is not measured efficiency. Set to 1 for the ideal CEA case.
P.cea_chamber_pressure_pa = 400 * C.PSI_TO_PA; % [Pa absolute] CEA source condition
P.cea_o_f_ratio           = 2.3;              % [unitless] CEA source condition
P.cea_expansion_ratio     = 4.81616475;        % [unitless] CEA source condition

% Burn time is a RESULT: the longest feasible point on a descending grid.
% Tanks are resized for every candidate. No apogee target is imposed.
P.solve_burn_time       = true;  % [logical] Solve before final sizing/flight
P.t_burn_max_s          = 20;    % [s] Thermal duration cap (not a thermal prediction)
P.dt_burn_search_s      = 0.05;  % [s] Burn-duration search resolution
P.t_burn_s             = NaN;   % [s] Filled by solveBurnTime; never use unresolved
P.p_regulator_margin_pa = 0;     % [Pa differential] TODO: specify regulator headroom
% Zero headroom gives the ideal pressure limit only. Review actual regulator
% data before treating the duration as an achievable hardware operating point.

% --- 1.2 Propellants & Pressurant ---
P.ox_density_kgm3             = 1141;          % [kg/m^3]  Density of Liquid Oxygen
P.fuel_density_kgm3           = 820;           % [kg/m^3]  Density of Jet-A
P.pressurant_molar_mass_kgmol = 0.0280134;     % [kg/mol]  Molar mass of Nitrogen (N2)
P.residual_fraction           = 0.0;           % %%% TEMPORARY VALUE %%% [~] Percentage of fuel left over in tank after burnout

% 400 psia chamber pressure alone does not determine either tank pressure.
P.p_op_ox_tank_pa         = 650 * C.PSI_TO_PA; % [Pa absolute] TODO: review feed budget
P.p_op_fuel_tank_pa       = 650 * C.PSI_TO_PA; % [Pa absolute] TODO: review feed budget
P.p_fill_ambient_pa      = 101325;              % [Pa absolute] Fill-site assumption
P.p_storage_gauge_pa     = 4500 * C.PSI_TO_PA;  % [Pa gauge] SCOTT service rating
P.p_storage_pressurant_pa = P.p_storage_gauge_pa + P.p_fill_ambient_pa; % [Pa absolute]
P.ox_temp_k               = 90.19; % [K] Source document LOX inlet temperature
P.fuel_temp_k             = 293;   % [K] Source document Jet-A inlet temperature

% Pressurant fill temperature — the temperature at which the tank is
% filled and stored pre-launch.  Used to compute how much gas mass
% fits in the storage tank and for the required storage volume check.

P.pressurant_fill_temp_k  = 294;                   % [K] Temperature of pressurant gas at time of filling (always ambient)

% Standard conditions for gas flow calculations (SCFM)
P.standard_temperature_k  = 20 + C.C_TO_K_OFFSET;  % [K] Standard temperature for volumetric flow (20 C)
P.standard_pressure_pa    = 101325;                % [Pa] Standard pressure for volumetric flow (1 atm)

% Legacy alias — kept so that any old code referencing
% P.pressurant_temp_k still works.  Points to the fill temperature.
P.pressurant_temp_k       = P.pressurant_fill_temp_k; % [K] Alias for backwards compatibility

% --- 1.3 Tank Construction Properties ---
P.prescribe_t = 0;      % [unitless] 1 - Prescribe tank thicknesses, 0 - calculate optimal tank thickness

% Prescribed wall thicknesses — only applied inside calcMassAndSizing if prescribe_t = 1
P.t_cyl_ox_prescribed_m     = 0.120*2.54/100;  % [m] LOX tank cylinder thickness
P.t_cyl_fuel_prescribed_m   = 0.120*2.54/100;  % [m] Fuel tank cylinder thickness
P.t_pressurant_prescribed_m = 0.337*2.54/100;  % [m] Pressurant tank wall thickness

% --- 1.3b COTS Pressurant Tank ---
% Toggle between a purchased off-the-shelf pressure vessel (true) and the
% calculated composite overwrapped pressure vessel / COPV math (false).
% When use_cots_tank = true, the COPV material properties in Section 1.4
% are ignored and the specs below are used instead.
%
% Selected product: SCOTT 60 Min. 4500 PSI reconditioned cylinder.
% https://www.scbasalesco.com/product/scott-60-min-4500-psi-carbon-fiber-cylinder-reconditioned/
% Seller lists 13 lb and 24 x 7 x 7 in, but does not identify a part number,
% water capacity, or installed valve envelope (valve sold separately).
% Use the 3M SCOTT 804723-01 assembly as a PROVISIONAL matching reference:
% https://multimedia.3m.com/mws/media/1575860O/3m-scott-cylinders-brochure.pdf
% Page 4: EMPTY mass WITH valve = 12.7 lb, FULL = 19.2 lb (do not use full
% mass as dry mass); 550 in^3 water volume, 24.6 in with valve, 6.9 in OD.
% Confirm actual cylinder part number and chosen valve before final sizing.
%
% Wall thickness and inner diameter are ESTIMATED as this is a carbon fiber
% wrapped vessel over an aluminum liner (DOT-SP-10915).
P.use_cots_tank = true;                      % [unitless] true - use COTS tank specs, false - calculate COPV
P.pressurant_tank_name = 'SCOTT 60 Min 4500 psig (804723-01 reference)';

P.cots_tank_mass_kg           = 12.7 * C.LBM_TO_KG; % [kg] Empty assembly WITH valve
P.cots_tank_volume_m3         = 550 * C.IN_TO_M^3;  % [m^3] Water volume (~9.013 L)
P.cots_tank_outer_diameter_m  = 6.9 * C.IN_TO_M;    % [m] Reference assembly OD
P.cots_tank_length_m          = 24.6 * C.IN_TO_M;   % [m] Reference length WITH valve

% --- ESTIMATED dimensions ---
% For a 4500 PSI composite cylinder, combined thickness (liner + wrap)
% is not provided by the seller. Retain 12 mm as a thermal-area estimate;
% this is not a manufacturer wall specification or a strength calculation.
P.cots_tank_wall_thickness_m  = 0.012;                                                       % %%% ESTIMATED %%% [m] Wall thickness (~12 mm)
P.cots_tank_inner_diameter_m  = P.cots_tank_outer_diameter_m - 2 * P.cots_tank_wall_thickness_m; % [m] Inner diameter (computed from OD and wall thickness)

% --- Internal surface area estimate ---
% Assumes hemispherical end caps (common for small high-pressure cylinders).
% Computed from inner diameter and internal volume.
%   Two hemispheres = one sphere: V_hemi = (4/3)*pi*ri^3
%   Cylinder length from remaining volume: L_cyl = (V_total - V_hemi) / (pi*ri^2)
%   Total area = 4*pi*ri^2 (sphere) + 2*pi*ri*L_cyl (cylinder wall)
ri_cots_m       = P.cots_tank_inner_diameter_m / 2;                                   % [m]   Inner radius
v_hemi_cots_m3  = (4/3) * pi * ri_cots_m^3;                                           % [m^3] Volume of two hemispherical end caps
l_cyl_cots_m    = (P.cots_tank_volume_m3 - v_hemi_cots_m3) / (pi * ri_cots_m^2);    % [m]   Length of cylindrical section (internal)
P.cots_tank_internal_area_m2 = 4*pi*ri_cots_m^2 + 2*pi*ri_cots_m*l_cyl_cots_m;      % %%% ESTIMATED %%% [m^2] Total internal surface area

% --- Wall thermal mass ---
% For the blowdown model, we need the mass and specific heat of the tank
% wall to track how much thermal energy the wall can supply to the cooling
% gas.  The total spec-sheet mass includes the valve (~0.6 kg).  We
% subtract the valve mass to get the wall mass alone.
P.cots_tank_valve_mass_kg = 0.6;                                                       % %%% ESTIMATED %%% [kg] Approximate mass of the cylinder valve
P.cots_tank_wall_mass_kg  = P.cots_tank_mass_kg - P.cots_tank_valve_mass_kg;          % [kg]  Tank wall mass (total - valve)

% --- 1.4 Vehicle Geometry & Materials ---
% Assumption: Both LOX and Fuel tanks are cylinders of the same diameter

% Vehicle OD is exactly eight inches; tank OD accounts for radial space.
P.d_vehicle_outer_m = 8 * C.IN_TO_M;    % [m] Vehicle outer diameter
P.wall_thickness_m  = 0*2.54/100;      % [m] Vehicle airframe wall thickness
P.inner_clearance_m = 0*2.54/100;      % [m] Clearance between tank and vehicle inner wall
% TODO: replace the inherited zero wall/clearance placeholders from CAD.
P.d_tank_outer_m = P.d_vehicle_outer_m - 2*P.wall_thickness_m - 2*P.inner_clearance_m; % [m]

% --- Tank Stackup Spacing & Order ---
% These clear axial gaps are included in tank-stack length and its plot.
% Bottom to top: LOX tank, Jet-A tank, then nitrogen pressurant tank.
P.gap_lox_fuel_m  = 6 * C.IN_TO_M;   % [m] 6 in between LOX and Jet-A tanks
P.gap_fuel_pres_m = 12 * C.IN_TO_M;  % [m] 12 in between Jet-A and nitrogen tanks
P.stack_order     = 'LOX_BOTTOM_BASELINE'; % Order of tanks from bottom to top

% --- Other Vehicle Sections (Defined for Future Layout Work) ---
% Listed from bottom to top, excluding the tanks and active gaps above.
% These lengths are NOT yet included in sizing, the length constraint, or
% the tank-stack plot. They do not change mass or flight performance.
P.l_engine_m       = 13 * C.IN_TO_M; % [m] Engine length at the vehicle bottom
P.gap_engine_lox_m = 10 * C.IN_TO_M; % [m] Engine-bay space between engine and LOX tank
P.l_avionics_bay_m = 12 * C.IN_TO_M; % [m] Avionics bay immediately above nitrogen tank
P.l_recovery_bay_m = 6 * C.IN_TO_M;  % [m] Recovery bay above avionics
P.l_nose_cone_m    = 30 * C.IN_TO_M; % [m] Nose cone above recovery

% Material Properties for LOX Tank
P.material_density_ox_kgm3        = 2700;   % %%% TEMPORARY VALUE %%%  [kg/m^3] TODO: Define this value
P.material_allowable_stress_ox_pa = 2.76e8; % %%% TEMPORARY VALUE %%%  [Pa]     TODO: Define this value

% Material Properties for Fuel Tank
P.material_density_fuel_kgm3          = 2700;   % %%% TEMPORARY VALUE %%%  [kg/m^3] TODO: Define this value
P.material_allowable_stress_fuel_pa   = 2.76e8; % %%% TEMPORARY VALUE %%%  [Pa]     TODO: Define this value

% Material Properties for Pressurant Tank
P.material_density_liner_kgm3             = 2700;   % %%% TEMPORARY VALUE %%%  [kg/m^3] TODO: Define this value
P.t_liner_m                               = 0;      % %%% TEMPORARY VALUE %%%  [m]      Thickness of COPV liner
P.material_density_pressurant_kgm3        = 2700;   % %%% TEMPORARY VALUE %%%  [kg/m^3] TODO: Define this value
P.material_allowable_stress_pressurant_pa = 2.76e8; % %%% TEMPORARY VALUE %%%  [Pa]     TODO: Define this value

% --- 1.5 Design Margins & Factors ---
P.safety_factor = 1.5;  % [unitless] Safety factor for pressure vessels

% Joint efficiency can differ based on tank material and welding process
P.joint_efficiency_ox_tank         = 0.8; % %%% TEMPORARY VALUE %%%  [unitless] TODO: Define this value
P.joint_efficiency_fuel_tank       = 0.8; % %%% TEMPORARY VALUE %%%  [unitless] TODO: Define this value
P.joint_efficiency_pressurant_tank = 0.8; % %%% TEMPORARY VALUE %%%  [unitless] TODO: Define this value

P.corrosion_allowance_m = 0.0002;  % %%% TEMPORARY VALUE %%%  [m]        Extra thickness for material degradation
P.ullage_fraction_ox    = 0.05;     % %%% TEMPORARY VALUE %%%  [unitless] Percent of empty volume in tanks (e.g., 0.1 for 10%)
P.ullage_fraction_fuel  = 0.001;     % %%% TEMPORARY VALUE %%%  [unitless] Percent of empty volume in tanks (e.g., 0.1 for 10%)

% --- 1.6 Mass Assumptions ---
% NOTE: The combined mass of miscellaneous items (payload, structure, fins,
% avionics, recovery) and plumbing (valves, lines) is assumed to equal the
% total dry tank mass (LOX tank + Fuel tank + Pressurant tank, all empty).
% calcMassAndSizing computes that baseline allowance after tank masses are
% known. The extra mass below is then added ONCE to that allowance.
P.m_additional_dry_kg = 0; % [kg] Added hardware/payload mass for vehicle mass studies
% This mass stays onboard through burnout. It changes vehicle mass, TWR and
% flight performance, but does not change bottle geometry or thermal mass.
% Leave it at zero to use only the existing miscellaneous/plumbing allowance.

% --- 1.7 Design Constraints ---
P.l_airframe_max_m  = 3.048;   % [m]     Maximum allowable vehicle length
P.twr_minimum_ratio = 5;       % [ratio] Thrust to Weight ratio
% Other vehicle sections above are reserved for future layout work. Keep
% this separate allowance at zero while the constraint covers tanks/gaps.
P.l_non_tank_allowance_m = 0;  % [m] Additional length included in the sizing constraint

% --- 1.8 Pressurant Thermal Analysis Parameters ---
% These inputs control the transient ullage gas thermal model

% Toggle: true = use transient thermal model (more accurate, lower mass)
%         false = use isothermal model only (conservative worst-case)
P.use_thermal_model = true; % [unitless] true - use transient thermal model, false - isothermal only

% Convective heat transfer coefficient [W/(m^2*K)]
% This is the most important and most uncertain parameter in the analysis.
% It controls how fast the ullage gas loses heat to the propellant surface.
% Recommended values:
%   Conservative (quiescent):       h = 50   W/(m^2*K) — use for structural sizing
%   Moderate (natural convection):  h = 100  W/(m^2*K) — use for mass budgets
%   Aggressive (forced convection): h = 200  W/(m^2*K) — performance upper bound
P.h_convection_ox_wm2k   = 100;   % [W/(m^2*K)] Heat transfer coefficient for LOX tank (big effect)
P.h_convection_fuel_wm2k = 100;    % [W/(m^2*K)] Heat transfer coefficient for Fuel tank (not that big of an effect, there isn't as much of a temp. diff.)

% Nitrogen gas specific heat at constant pressure
% Approximately constant over the 90-294 K range at moderate pressures.
P.cp_n2_jkgk = 1040;              % [J/(kg*K)] Specific heat of N2 at constant pressure

% Timestep for the thermal simulation (forward Euler method)
% 0.01 s gives 2000 steps over the maximum 20 s burn.
P.dt_thermal_s = 0.01;            % [s] Timestep for the transient thermal model

% --- 1.8b Pressurant Blowdown Model Parameters ---
% The blowdown model tracks the pressurant tank gas temperature as it
% cools due to expansion during the burn.  This cooling means the gas
% entering the propellant tanks gets progressively colder, which increases
% the total pressurant mass requirement compared to the V1 thermal model.
%
% Toggle: true = coupled blowdown + thermal model (most accurate)
%         false = V1 thermal model only (constant inlet temp, optimistic)
P.use_blowdown_model = true; % [unitless] true - coupled blowdown model, false - V1 constant inlet temp

% Nitrogen gas properties (additional, needed for blowdown energy balance)
P.cv_n2_jkgk = 743;    % [J/(kg*K)]  Specific heat of N2 at constant volume
P.gamma_n2   = 1.4;    % [unitless]  Specific heat ratio for N2, gamma = cp/cv

% Internal convective heat transfer coefficient for the pressurant tank wall
% This controls how fast the aluminum tank wall can heat the expanding gas.

P.h_wall_pressurant_wm2k = 50;    % [W/(m^2*K)] Internal convective HTC for pressurant tank (conservative)

% Aluminum 6061 specific heat (for tank wall thermal mass)
P.c_wall_pressurant_jkgk = 896;   % [J/(kg*K)]  Specific heat of Al 6061

% --- 1.9 Vehicle Aerodynamic Properties ---
P.dt_flight_s = 0.01;      % [s] RK4 flight integration timestep
P.t_flight_max_s = 300;    % [s] Maximum flight integration horizon
% PLACEHOLDER: four-inch RASAero coefficients, applied to the eight-inch
% reference area. Replace with Scorpion aero data; apogee is provisional.
model_root = fileparts(fileparts(mfilename('fullpath')));
rasaero_data = readtable(fullfile(model_root, '4in_RASAero_CD_data.CSV'));
P.rasaero_data_0_AoA = rasaero_data(rasaero_data.Alpha == 0,:); P.rasaero_data_0_AoA = P.rasaero_data_0_AoA(1:end-1,:);  % [~] Seperate out data for 0 degree angle of attack (also trim to be same size as 4 deg array)
P.rasaero_data_2_AoA = rasaero_data(rasaero_data.Alpha == 2,:); P.rasaero_data_2_AoA = P.rasaero_data_2_AoA(1:end-1,:);  % [~] Seperate out data for 2 degree angle of attack (also trim to be same size as 4 deg array)
P.rasaero_data_4_AoA = rasaero_data(rasaero_data.Alpha == 4,:);                                                            % [~] Seperate out data for 4 degree angle of attack

% --- 2.0 Write Data to Excel Spreadsheet ---
P.writedata = true;                 % [unitless] true - write outputs to excel spreadsheet, false - do not write outputs
P.writefilename = 'Outputs.xlsx';   % [unitless] Name of excel file to write outputs to

end
