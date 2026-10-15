function [P, B] = solveBurnTime(P, C)
% solveBurnTime - Choose HOW LONG to burn before final tank sizing/flight.
%
% Why this is a separate stage:
%   At fixed engine flow, a longer burn requires more LOX and fuel. That
%   changes tank lengths, wet mass/TWR, and the nitrogen needed to empty
%   the tanks. Those quantities must be recalculated for each proposed burn.
%
% Called once by LiquidFlightVehicle.m after getInputs. This file:
%   1. Checks the input limits.
%   2. Tries durations from the thermal cap downward (normally 0.05 s steps).
%   3. Uses calcMassAndSizing, including its pressurant thermal calculation,
%      to check each proposed duration. The local helper below handles this.
%   4. Returns the first passing duration in P.t_burn_s and its results in B.
%
% The main script then sizes that selected design once and simulates flight.
% B also records why the immediately longer candidate failed. This is the
% longest burn on the search grid, conditional on the input assumptions.
% Edit limits in Vehicles/Scorpion.m; edit the search/constraint logic here.

% --- 1. Check the input limits and model options ---

if ~P.use_cots_tank || ~P.use_thermal_model || ~P.use_blowdown_model
    error('FlightVehicle:BurnModel', ...
        'Automatic burn sizing requires the fixed COTS tank and coupled thermal/blowdown model.');
end
validateattributes(P.t_burn_max_s, {'numeric'}, {'scalar','real','finite','positive'});
validateattributes(P.dt_burn_search_s, {'numeric'}, {'scalar','real','finite','positive','<=',P.t_burn_max_s});
validateattributes(P.dt_thermal_s, {'numeric'}, {'scalar','real','finite','positive'});
validateattributes(P.residual_fraction, {'numeric'}, {'scalar','real','finite','>=',0,'<',1});
validateattributes(P.ullage_fraction_ox, {'numeric'}, {'scalar','real','finite','>',0,'<',1});
validateattributes(P.ullage_fraction_fuel, {'numeric'}, {'scalar','real','finite','>',0,'<',1});
validateattributes(P.p_regulator_margin_pa, {'numeric'}, {'scalar','real','finite','nonnegative'});
validateattributes(P.l_non_tank_allowance_m, {'numeric'}, {'scalar','real','finite','nonnegative'});
validateattributes(P.wall_thickness_m, {'numeric'}, {'scalar','real','finite','nonnegative'});
validateattributes(P.inner_clearance_m, {'numeric'}, {'scalar','real','finite','nonnegative'});
positive_inputs = [P.d_tank_outer_m, P.cots_tank_volume_m3, P.cots_tank_mass_kg, ...
    P.cots_tank_wall_mass_kg, P.cots_tank_internal_area_m2, P.cots_tank_length_m, ...
    P.cots_tank_outer_diameter_m, P.cots_tank_inner_diameter_m, P.ox_density_kgm3, ...
    P.fuel_density_kgm3, P.ox_temp_k, P.fuel_temp_k, P.pressurant_fill_temp_k, ...
    P.l_airframe_max_m, P.twr_minimum_ratio, P.o_f_ratio, P.p_storage_pressurant_pa];
validateattributes(positive_inputs, {'numeric'}, {'real','finite','positive'});
if P.p_op_ox_tank_pa <= P.p_chamber_pa || P.p_op_fuel_tank_pa <= P.p_chamber_pa
    error('FlightVehicle:FeedPressure', 'Both feed pressures must exceed chamber pressure.');
end
P.p_pressurant_min_pa = max(P.p_op_ox_tank_pa, P.p_op_fuel_tank_pa) + P.p_regulator_margin_pa; % [Pa absolute]
if ~isfinite(P.p_pressurant_min_pa) || P.p_storage_pressurant_pa <= P.p_pressurant_min_pa
    error('FlightVehicle:StoragePressure', 'Storage pressure must exceed feed pressure plus regulator margin.');
end
if P.cots_tank_outer_diameter_m > P.d_tank_outer_m
    error('FlightVehicle:TankFit', 'The selected pressurant cylinder exceeds the available airframe diameter.');
end

% --- 2. Try durations from longest to shortest ---
% Include the exact cap even when it is not an integer multiple of the step.
t_candidates_s = P.t_burn_max_s:-P.dt_burn_search_s:P.dt_burn_search_s;
P.quiet_thermal_checks = true; % Avoid hundreds of diagnostic blocks in a trade study.
next_rejected_burn_s = NaN;    % [s] NaN means the cap itself passed.
next_rejected_reason = 'Thermal duration cap';
for t_candidate_s = t_candidates_s
    P.t_burn_s = t_candidate_s; % [s] Trial duration, not a retained design input
    B = evaluateBurnCandidate(P, C);
    if B.is_feasible
        B.next_rejected_burn_s = next_rejected_burn_s;
        B.limiting_constraint = next_rejected_reason;
        B.dt_search_s = P.dt_burn_search_s; % [s] Explicit resolution of the result
        P.quiet_thermal_checks = false;
        return
    end
    next_rejected_burn_s = t_candidate_s;
    next_rejected_reason = B.reason;
end
error('FlightVehicle:NoFeasibleBurn', ...
    'No feasible burn on the %.3f s grid up to %.3f s. Last rejection: %s.', ...
    P.dt_burn_search_s, P.t_burn_max_s, next_rejected_reason);
end

% =========================================================================
% Local helper: size ONE proposed burn and explain any failed constraint.
% Only solveBurnTime calls this; no separate file or user-facing entry point.
% =========================================================================
function B = evaluateBurnCandidate(P, C)
% --- 3. Size and check one proposed duration (private to this file) ---
% P.t_burn_s is the trial duration. B.is_feasible says whether it passes;
% B.reason explains a rejection. This does not simulate the flight.
% Explicit output names make the existing positional sizing API readable.
% Expected infeasible designs return a reason; programming errors still fail.
B.t_burn_s = P.t_burn_s; % [s]
B.is_feasible = false;
B.reason = '';
try
    [~, ~, ~, m_ox_kg, m_fuel_kg, ...
        ~, ~, ~, ~, ~, ~, ~, l_cyl_ox_m, l_cyl_fuel_m, ...
        ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ...
        l_total_vehicle_m, m_total_kg, m_final_kg, twr_ratio, ~, ...
        ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ...
        T_ox_history_K, T_fuel_history_K, t_history_s, ...
        T_pt_history_K, T_wall_history_K, p_pt_history_pa, m_pt_history_kg] = calcMassAndSizing(P, C);
catch ME
    if strcmp(ME.identifier, 'FlightVehicle:PressureDropout') || ...
            strcmp(ME.identifier, 'FlightVehicle:TankGeometry')
        B.reason = ME.message;
        return
    end
    rethrow(ME);
end

B.l_total_vehicle_m = l_total_vehicle_m; % [m] Stack plus non-tank allowance
B.m_total_kg = m_total_kg;               % [kg] Liftoff mass
B.m_propellant_kg = m_ox_kg + m_fuel_kg;  % [kg] Loaded LOX + fuel
B.twr_ratio = twr_ratio;                 % [unitless] Reference liftoff TWR
B.p_pressurant_min_pa = min(p_pt_history_pa); % [Pa absolute] Whole-burn minimum
states = [m_total_kg, m_final_kg, twr_ratio, l_total_vehicle_m, ...
    T_ox_history_K, T_fuel_history_K, T_pt_history_K, T_wall_history_K, ...
    p_pt_history_pa, m_pt_history_kg];
if isempty(p_pt_history_pa) || any(~isfinite(states)) || any(states <= 0) || ...
        abs(t_history_s(end) - P.t_burn_s) > 1e-9
    B.reason = 'Invalid or incomplete thermal/sizing solution';
elseif l_cyl_ox_m < 0 || l_cyl_fuel_m < 0
    B.reason = 'Tank end-cap geometry';
elseif B.p_pressurant_min_pa < P.p_pressurant_min_pa
    B.reason = 'Pressurant pressure including regulator margin';
elseif l_total_vehicle_m > P.l_airframe_max_m
    B.reason = 'Available stack length';
elseif twr_ratio < P.twr_minimum_ratio
    B.reason = 'Minimum liftoff thrust-to-weight ratio';
else
    B.is_feasible = true;
end
end
