function runModelChecks()
% runModelChecks - OPTIONAL numerical checks after editing the model's math.
% Run manually: addpath('Extra_Function'); runModelChecks
% This never runs from LiquidFlightVehicle and never writes output files.
% It uses your current Scorpion inputs; comparisons are physical balances,
% design limits and timestep convergence, not a frozen expected burn time.
model_root = fileparts(fileparts(mfilename('fullpath')));
cd(model_root);
addpath(fullfile(model_root,'V3_Files'), fullfile(model_root,'Vehicles'));
C = getConstants();
P = getInputs('Scorpion',C);
[P,B] = solveBurnTime(P,C);

% --- 1. The selected burn must satisfy the limits; the next longer one fails.
assert(B.is_feasible && P.t_burn_s <= P.t_burn_max_s);
assert(B.p_pressurant_min_pa >= P.p_pressurant_min_pa);
assert(B.l_total_vehicle_m <= P.l_airframe_max_m);
assert(B.twr_ratio >= P.twr_minimum_ratio);
if isfinite(B.next_rejected_burn_s)
    Q = P; Q.t_burn_max_s = B.next_rejected_burn_s;
    [Q,~] = solveBurnTime(Q,C);
    assert(abs(Q.t_burn_s-P.t_burn_s) < 1e-9);
end
% A cap set to a known feasible burn must be accepted exactly.
Q = P; Q.t_burn_max_s = P.t_burn_s;
[Q,cap_result] = solveBurnTime(Q,C);
assert(abs(Q.t_burn_s-P.t_burn_s) < 1e-9);
assert(strcmp(cap_result.limiting_constraint,'Thermal duration cap'));

% --- 2. Propellant leaves the vehicle; nitrogen moves between tanks onboard.
% Named outputs show which quantities the physical balance is checking.
P.quiet_thermal_checks = true;
[m_dot_total_kgs, ~, ~, ~, ~, d_vehicle_outer_m, ...
    ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, m_n2_total_kg, ...
    ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, m_total_kg, m_final_kg, ...
    ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, t_thermal_s, ...
    ~, ~, ~, m_bottle_kg, m_ox_ullage_kg, m_fuel_ullage_kg] = calcMassAndSizing(P,C);
assert(abs(m_total_kg-m_final_kg-m_dot_total_kgs*P.t_burn_s) < 1e-9);
n2_history_kg = m_bottle_kg + m_ox_ullage_kg + m_fuel_ullage_kg;
assert(max(abs(n2_history_kg-n2_history_kg(1))) < 1e-9);
assert(abs(m_n2_total_kg-n2_history_kg(1)) < 1e-9);
assert(abs(t_thermal_s(end)-P.t_burn_s) < 1e-9);

% --- 3. Tighter limits must not permit a longer burn.
% Copies Q are in memory only; no vehicle input file is changed.
Q = P; Q.l_airframe_max_m = 0.95*B.l_total_vehicle_m;
checkStricterLimit(Q,P,C);
Q = P; Q.twr_minimum_ratio = 1.05*B.twr_ratio;
checkStricterLimit(Q,P,C);
Q = P; Q.p_regulator_margin_pa = P.p_regulator_margin_pa + 100*C.PSI_TO_PA;
checkStricterLimit(Q,P,C);
% An oversized cylinder and impossible length must be rejected explicitly.
Q = P; Q.cots_tank_outer_diameter_m = 1.1*P.d_tank_outer_m;
assertError(@() solveBurnTime(Q,C),'FlightVehicle:TankFit');
Q = P; Q.l_airframe_max_m = 0.5*P.cots_tank_length_m;
assertError(@() solveBurnTime(Q,C),'FlightVehicle:NoFeasibleBurn');
Q = P; Q.use_blowdown_model = false;
assertError(@() solveBurnTime(Q,C),'FlightVehicle:BurnModel');

% --- 4. Smaller timesteps should not materially change the answer.
[h_max_m, drag_n, maxq_pa, h_m, ~, ~, t_s, ground_index] = ...
    runFlightSimulation(m_total_kg,m_final_kg,m_dot_total_kgs,d_vehicle_outer_m,P,C);
assert(h_max_m > 0 && drag_n > 0 && maxq_pa > 0);
assert(~isempty(ground_index) && ground_index == numel(t_s) && h_m(end) < 0);
assert(any(abs(t_s-P.t_burn_s) < 1e-9));
Q = P; Q.dt_flight_s = P.dt_flight_s/2;
h_refined_m = runFlightSimulation(m_total_kg,m_final_kg,m_dot_total_kgs,d_vehicle_outer_m,Q,C);
assert(abs(h_max_m-h_refined_m) < 1); % [m] Allowed apogee change on step halving
Q = P; Q.dt_thermal_s = P.dt_thermal_s/2;
[Q,~] = solveBurnTime(Q,C);
assert(abs(Q.t_burn_s-P.t_burn_s) <= P.dt_burn_search_s + 1e-9);

fprintf('Model checks passed: burn %.3f s, wet mass %.3f kg, TWR %.3f.\n', ...
    P.t_burn_s,m_total_kg,B.twr_ratio);
end

function checkStricterLimit(Q,P,C)
% A tighter limit can shorten the burn or make the design infeasible.
try
    [Q,B] = solveBurnTime(Q,C);
catch ME
    if strcmp(ME.identifier,'FlightVehicle:NoFeasibleBurn')
        return
    end
    rethrow(ME);
end
assert(Q.t_burn_s <= P.t_burn_s + 1e-9);
assert(B.p_pressurant_min_pa >= Q.p_pressurant_min_pa);
assert(B.l_total_vehicle_m <= Q.l_airframe_max_m);
assert(B.twr_ratio >= Q.twr_minimum_ratio);
end

function assertError(action,expected_identifier)
% Keep failure-case checks readable without adding a test framework.
try
    action();
catch ME
    assert(strcmp(ME.identifier,expected_identifier),'Unexpected error: %s',ME.message);
    return
end
error('Test:MissingError','Expected %s.',expected_identifier);
end
