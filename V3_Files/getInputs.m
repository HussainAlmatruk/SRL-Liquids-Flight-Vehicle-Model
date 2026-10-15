function P = getInputs(vehicle_name, C, overrides)
%{
---------------------------------------------------------------------------
getInputs
  Loads the vehicle file selected in the main script, then derives Scorpion
  engine geometry, reference thrust and Isp from its CEA inputs. The vehicle
  file holds editable assumptions; this file holds their engine equations.

Input:
  vehicle_name - [string] Name of the vehicle configuration to use (e.g., 'Taipan')
  C            - [struct] Constants struct from getConstants()
  overrides    - [struct, optional] Session input edits, used by the UI.
                 Omitting this argument keeps the script workflow unchanged.

Output:
  P - [struct] Vehicle inputs plus derived reference engine values.
               Scorpion burn time is resolved next by solveBurnTime.
---------------------------------------------------------------------------
%}

% --- 1. Load editable inputs from Vehicles/<vehicle_name>.m ---
func = str2func(vehicle_name);
P = func(C);
P.vehicle_name = vehicle_name;

% Apply session edits before deriving engine performance. Vehicle files stay
% the source of defaults; editing a UI case never writes back to those files.
if nargin >= 3 && ~isempty(fieldnames(overrides))
    names = fieldnames(overrides);
    for i = 1:numel(names)
        if ~isfield(P, names{i})
            error('FlightVehicle:UnknownInput', 'Unknown input: %s', names{i});
        end
        P.(names{i}) = overrides.(names{i});
    end
    % Refresh dependent values originally evaluated in the vehicle file.
    % They must follow edited dimensions/temperatures, not the old defaults.
    P.pressurant_temp_k = P.pressurant_fill_temp_k;
    if isfield(P, 'p_storage_gauge_pa')
        P.p_storage_pressurant_pa = P.p_storage_gauge_pa + P.p_fill_ambient_pa;
    end
    if isfield(P, 'd_vehicle_outer_m')
        P.d_tank_outer_m = P.d_vehicle_outer_m - 2*P.wall_thickness_m - 2*P.inner_clearance_m;
    end
    P.cots_tank_inner_diameter_m = P.cots_tank_outer_diameter_m - 2*P.cots_tank_wall_thickness_m;
    ri_cots_m = P.cots_tank_inner_diameter_m / 2; % [m]
    v_hemi_cots_m3 = (4/3)*pi*ri_cots_m^3; % [m^3]
    l_cyl_cots_m = (P.cots_tank_volume_m3-v_hemi_cots_m3)/(pi*ri_cots_m^2); % [m]
    P.cots_tank_internal_area_m2 = 4*pi*ri_cots_m^2 + 2*pi*ri_cots_m*l_cyl_cots_m; % [m^2]
    P.cots_tank_wall_mass_kg = P.cots_tank_mass_kg - P.cots_tank_valve_mass_kg;
end

% Taipan already supplies thrust and Isp. Only Scorpion needs the engine
% derivation below; returning here preserves all heritage inputs.
if ~isfield(P, 'c_eff_vac_ideal_ms')
    return
end

% --- 2. Derive Scorpion nozzle geometry and reference engine performance ---
% Read this section after Vehicles/Scorpion.m. It converts the CEA inputs
% into the values needed by sizing: throat area, thrust, effective velocity,
% and Isp. No propellant tanks or burn duration are calculated at this stage.
% The same net-thrust equation is written directly in runFlightSimulation
% for the changing ambient pressure during ascent.
validateattributes(P.m_dot_total_kgs, {'numeric'}, {'scalar','real','finite','positive'});
validateattributes(P.p_chamber_pa, {'numeric'}, {'scalar','real','finite','positive'});
validateattributes(P.d_nozzle_exit_m, {'numeric'}, {'scalar','real','finite','positive'});
validateattributes(P.c_star_ms, {'numeric'}, {'scalar','real','finite','positive'});
validateattributes(P.c_eff_vac_ideal_ms, {'numeric'}, {'scalar','real','finite','positive'});
validateattributes(P.thrust_efficiency_ratio, {'numeric'}, {'scalar','real','finite','>',0,'<=',1});
validateattributes(P.p_ambient_reference_pa, {'numeric'}, {'scalar','real','finite','positive'});

% c* = Pc*At/mdot; the supplied CEA expansion ratio is tied to this throat.
P.a_nozzle_throat_m2 = P.m_dot_total_kgs * P.c_star_ms / P.p_chamber_pa; % [m^2]
P.d_nozzle_throat_m  = sqrt(4 * P.a_nozzle_throat_m2 / pi);             % [m]
P.a_nozzle_exit_m2   = pi * P.d_nozzle_exit_m^2 / 4;                   % [m^2]
P.nozzle_expansion_ratio = P.a_nozzle_exit_m2 / P.a_nozzle_throat_m2;   % [unitless]
% Prevent silently reusing a CEA state after changing the engine design.
if abs(P.p_chamber_pa / P.cea_chamber_pressure_pa - 1) > 1e-6 || ...
        abs(P.o_f_ratio - P.cea_o_f_ratio) > 1e-6 || ...
        abs(P.nozzle_expansion_ratio / P.cea_expansion_ratio - 1) > 1e-3
    error('FlightVehicle:StaleCEA', ...
        'Engine point changed. Rerun CEA and update source conditions and performance values.');
end
% CEA Ivac [m/s] includes exit-pressure thrust. Do not add Pe*Ae again.
P.f_vac_ideal_n = P.m_dot_total_kgs * P.c_eff_vac_ideal_ms; % [N]
P.f_reference_ideal_n = P.f_vac_ideal_n - P.p_ambient_reference_pa * P.a_nozzle_exit_m2; % [N]
P.f_thrust_n = P.thrust_efficiency_ratio * P.f_reference_ideal_n; % [N] Reference net thrust
if P.f_thrust_n <= 0
    error('FlightVehicle:InvalidThrust', 'Reference thrust must be positive.');
end
P.c_eff_reference_ms = P.f_thrust_n / P.m_dot_total_kgs; % [m/s] Effective velocity
P.i_sp_s = P.c_eff_reference_ms / C.g_earth_ms2;         % [s] Derived reference Isp
% Small differences are expected because the CEA table entries are rounded.
P.f_cea_rounding_difference_n = P.f_vac_ideal_n - ...
    (P.m_dot_total_kgs * P.v_exit_ms + P.p_exit_pa * P.a_nozzle_exit_m2); % [N]
if abs(P.f_cea_rounding_difference_n) > 0.001 * P.f_vac_ideal_n
    error('FlightVehicle:InconsistentCEA', 'CEA exit velocity, pressure and Ivac disagree by more than 0.1%%.');
end
end
