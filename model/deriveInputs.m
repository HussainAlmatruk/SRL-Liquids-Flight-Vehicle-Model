function P = deriveInputs(P, C)
%{
---------------------------------------------------------------------------
deriveInputs
  Calculates every value that depends on the typed inputs. This is the
  ONLY place derived inputs are made; the vehicle files hold typed values
  only. Called by getInputs after any UI edits are applied.

  What it adds to P:
    - Absolute pressures from gauge inputs (bottle fill, lock-up, MEOP)
    - Tank outer diameter (= vehicle OD for structural tanks)
    - Bottle inner diameter, internal surface area and wall mass
    - Engine geometry, liftoff thrust and Isp (deriveEnginePerformance)
    - Required tank pressures from the feed budget (feedPressureBudget)
    - Regulator data from Regulators/<regulator_name>.m
    - SCFM conversion factor
    - Aerodynamic tables from P.aero_data_file

Input:
  P - [struct] Typed inputs (with any session edits applied)
  C - [struct] Constants

Output:
  P - [struct] Same struct with the derived fields added
---------------------------------------------------------------------------
%}

model_root = fileparts(fileparts(mfilename('fullpath')));

%% --- 1. Absolute pressures ---
% Gauge readings are relative to local ambient. The bottle is read where it
% is filled; regulator and MEOP settings are referenced to the launch site.
P.p_storage_pressurant_pa = P.p_storage_gauge_pa + P.p_fill_ambient_pa;        % [Pa abs] Bottle at launch
P.p_regulator_lockup_pa   = P.p_regulator_lockup_gauge_pa + P.p_ambient_launch_pa; % [Pa abs] Lock-up
P.p_meop_pa               = P.p_meop_gauge_pa + P.p_ambient_launch_pa;           % [Pa abs] MEOP

%% --- 2. Tank diameter ---
% Structural tanks: wall and clearance are zero, so tank OD = vehicle OD.
P.d_tank_outer_m = P.d_vehicle_outer_m - 2*P.wall_thickness_m - 2*P.inner_clearance_m; % [m]

%% --- 3. Nitrogen bottle geometry and thermal mass ---
% Inner diameter from the OD and the ESTIMATED wall thickness. Internal
% area assumes hemispherical ends (two hemispheres = one sphere):
%   V_ends = (4/3)*pi*ri^3,   L_cyl = (V - V_ends)/(pi*ri^2)
%   A      = 4*pi*ri^2 + 2*pi*ri*L_cyl
P.cots_tank_inner_diameter_m = P.cots_tank_outer_diameter_m - 2*P.cots_tank_wall_thickness_m; % [m]
ri_cots_m      = P.cots_tank_inner_diameter_m / 2;                       % [m]
v_ends_cots_m3 = (4/3) * pi * ri_cots_m^3;                               % [m^3]
l_cyl_cots_m   = (P.cots_tank_volume_m3 - v_ends_cots_m3) / (pi * ri_cots_m^2); % [m]
P.cots_tank_internal_area_m2 = 4*pi*ri_cots_m^2 + 2*pi*ri_cots_m*l_cyl_cots_m;   % [m^2]
P.cots_tank_wall_mass_kg = P.cots_tank_mass_kg - P.cots_tank_valve_mass_kg;      % [kg] Wall only
if l_cyl_cots_m < 0 || P.cots_tank_wall_mass_kg <= 0
    error('FlightVehicle:BottleGeometry', ...
        'Bottle inputs are inconsistent: check diameter, wall thickness, volume and valve mass.');
end

%% --- 4. Engine performance at the launch site ---
P = deriveEnginePerformance(P, C);

%% --- 5. Required tank pressures (feed budget) ---
[P.p_tank_required_ox_pa, P.p_tank_required_fuel_pa, P.feed_budget] = feedPressureBudget(P, C);

%% --- 6. Regulator data ---
regulator_folder = fullfile(model_root, 'Regulators');
if ~exist(fullfile(regulator_folder, [P.regulator_name '.m']), 'file')
    error('FlightVehicle:UnknownRegulator', 'No regulator file Regulators/%s.m', P.regulator_name);
end
addpath(regulator_folder);
P.regulator = feval(P.regulator_name);

% Expected outlet at the chart's droop limit, after the check valve. If this
% is below the required tank pressure, the required-pressure limit will
% end the burn before the regulator reaches its droop limit (a warning,
% not an error: it is a legitimate design outcome).
p_lockup_psig = P.p_regulator_lockup_gauge_pa * C.PA_TO_PSI;
P.p_tank_at_droop_limit_pa = p_lockup_psig * (1 - P.regulator.droop_limit) * C.PSI_TO_PA ...
                             + P.p_ambient_launch_pa - P.dp_check_valve_pa;       % [Pa abs]

%% --- 7. SCFM conversion ---
% Standard density from the ideal-gas law (Z = 0.9998 at 1 atm, 20 C).
r_n2_jkgk = C.r_universal_jmolk / P.pressurant_molar_mass_kgmol;                  % [J/(kg*K)]
P.rho_standard_n2_kgm3 = P.standard_pressure_pa / (r_n2_jkgk * P.standard_temperature_k); % [kg/m^3]
P.scfm_per_kgs = C.M3_TO_FT3 * 60 / P.rho_standard_n2_kgm3;                        % [scfm per kg/s]

%% --- 8. Aerodynamic data ---
% PLACEHOLDER data set; only Mach and CD at 0 deg angle of attack are used.
[P.aero_mach, P.aero_cd] = loadAeroData(fullfile(model_root, P.aero_data_file));

end
