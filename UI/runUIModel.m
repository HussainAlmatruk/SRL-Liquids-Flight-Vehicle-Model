function R = runUIModel(vehicle_name, edits, progress)
% runUIModel - Run the existing model without opening figures or writing files.
% This is the only connection between the UI and the calculation functions.
% R contains the exact inputs, all 54 sizing outputs, all 8 flight outputs,
% additional flight histories, and presentation tables. No sandbox math.
% Can also be called from MATLAB without opening the UI:
%   R = runUIModel('Scorpion', struct('p_op_ox_tank_pa',650*6894.757293));
if nargin < 2, edits = struct(); end
if nargin < 3, progress = @(message) []; end
ui_folder = fileparts(mfilename('fullpath'));
model_root = fileparts(ui_folder);
% Add the UI folder before cd so the input helper remains available, even
% when this function is called directly from the UI folder without addpath.
addpath(ui_folder,fullfile(model_root,'V3_Files'),fullfile(model_root,'Vehicles'));
previous_folder = pwd;
restore_folder = onCleanup(@() cd(previous_folder));
cd(model_root); % Heritage aerodynamic input uses a relative filename.
assert(ismember(vehicle_name,{'Scorpion','Taipan'}), 'Choose Scorpion or Taipan.');
C = getConstants();
defaults = getInputs(vehicle_name,C);
uiInputDefinitions(defaults,C,edits);
progress('Loading inputs and checking engine data...');
P = getInputs(vehicle_name,C,edits);
validateattributes(P.d_tank_outer_m,{'numeric'},{'scalar','finite','positive'});
if P.use_cots_tank
    assert(P.cots_tank_inner_diameter_m > 0, ...
        'Cylinder outer diameter must exceed twice its wall thickness.');
    assert(P.cots_tank_wall_mass_kg > 0, ...
        ['Estimated valve mass (%.3f kg) must be less than Empty assembly mass (%.3f kg), ' ...
        'which already includes the valve. For extra vehicle weight, use Added vehicle mass.'], ...
        P.cots_tank_valve_mass_kg,P.cots_tank_mass_kg);
    assert(P.cots_tank_volume_m3 >= (4/3)*pi*(P.cots_tank_inner_diameter_m/2)^3, ...
        'Cylinder volume must fit the assumed hemispherical ends.');
end
log_text = '';
if isfield(P,'solve_burn_time') && P.solve_burn_time
    progress('Finding the longest feasible burn...');
    log_text = evalc('[P, B] = solveBurnTime(P,C);');
    P.burn_solution = B;
else
    validateattributes(P.t_burn_s,{'numeric'},{'scalar','finite','positive'});
    if isfield(P,'p_regulator_margin_pa')
        P.p_pressurant_min_pa = max(P.p_op_ox_tank_pa,P.p_op_fuel_tank_pa)+P.p_regulator_margin_pa;
    end
end
progress('Sizing tanks and calculating pressurant histories...');
% Keep the same explicit output order as LiquidFlightVehicle.m. evalc captures
% command-window diagnostics for the UI log; the evaluated text is fixed code.
sizing_log = evalc(['[S.m_dot_total_kgs,S.m_dot_ox_kgs,S.m_dot_fuel_kgs,' ...
 'S.m_ox_kg,S.m_fuel_kg,S.d_vehicle_outer_m,S.d_ox_tank_m,S.d_fuel_tank_m,' ...
 'S.t_cyl_ox_m,S.t_cyl_fuel_m,S.v_total_ox_tank_m3,S.v_total_fuel_tank_m3,' ...
 'S.l_cyl_ox_m,S.l_cyl_fuel_m,S.m_empty_ox_tank_kg,S.m_empty_fuel_tank_kg,' ...
 'S.m_pressurant_gas_kg,S.d_pressurant_tank_outer_m,S.r_pressurant_outer_m,' ...
 'S.r_pressurant_internal_m,S.t_pressurant_tank_m,S.l_cyl_pressurant_m,' ...
 'S.m_empty_pressurant_tank_kg,S.m_misc_and_plumbing_kg,S.l_ox_tank_total_m,' ...
 'S.l_fuel_tank_total_m,S.l_pressurant_tank_total_m,S.l_total_vehicle_m,' ...
 'S.m_total_kg,S.m_final_kg,S.twr_ratio,S.delta_v_ms,S.v_ox_m3,S.v_fuel_m3,' ...
 'S.v_pressurant_tank_m3,S.m_pressurant_gas_isothermal_kg,S.v_storage_isothermal_L,' ...
 'S.m_pressurant_gas_cold_kg,S.v_storage_cold_L,S.m_pressurant_gas_warm_kg,' ...
 'S.v_storage_warm_L,S.m_pressurant_gas_thermal_kg,S.v_storage_thermal_L,' ...
 'S.T_ox_history_K,S.T_fuel_history_K,S.t_history_s,S.T_pt_history_K,' ...
 'S.T_wall_history_K,S.p_pt_history_pa,S.m_pt_history_kg,S.m_ox_ullage_history_kg,' ...
 'S.m_fuel_ullage_history_kg,S.m_pressurant_gas_v1_thermal_kg,S.v_storage_v1_thermal_L]' ...
 ' = calcMassAndSizing(P,C);']);
% Manual-duration cases bypass the burn solver, so reject unusable geometry
% here before sending masses to the flight integrator.
assert(S.l_cyl_ox_m>=0 && S.l_cyl_fuel_m>=0 && S.l_cyl_pressurant_m>=0, ...
    'Tank volume is too small for its modeled end caps. Review burn, diameter and volume.');
assert(S.d_ox_tank_m>2*S.t_cyl_ox_m && S.d_fuel_tank_m>2*S.t_cyl_fuel_m, ...
    'Tank walls leave no usable interior.');
validateattributes([S.m_total_kg,S.m_final_kg,S.l_total_vehicle_m], ...
    {'numeric'},{'real','finite','positive'});
progress('Integrating flight...');
flight_log = evalc(['[F.h_max_m,F.f_drag_max_n,F.maxq_pa,F.altitude_m,F.velocity_ms,' ...
 'F.acceleration_ms2,F.t_s,F.end_of_flight_event,H] = runFlightSimulation(' ...
 'S.m_total_kg,S.m_final_kg,S.m_dot_total_kgs,S.d_vehicle_outer_m,P,C);']);
R.vehicle_name = vehicle_name;
R.completed_at = char(datetime('now','Format','yyyy-MM-dd HH:mm:ss'));
R.inputs = P; R.constants = C; R.sizing = S; R.flight = F; R.flight_history = H;
R.log = [log_text sizing_log flight_log];

% Tables are views of the returned data, not another sizing calculation.
% Retain the original (occasionally padded) heritage arrays above; trim only
% their display table at the first actual ground crossing.
last = numel(F.t_s);
ground = find(F.altitude_m < 0,1);
if ~isempty(ground), last = ground; end
R.flight_table = table(F.t_s(1:last)',F.altitude_m(1:last)', ...
    F.velocity_ms(1:last)',F.acceleration_ms2(1:last)', ...
    'VariableNames',{'time_s','altitude_m','velocity_ms','acceleration_ms2'});
names = fieldnames(H);
for i = 1:numel(names)
    R.flight_table.(names{i}) = H.(names{i})(1:last)';
end
R.thermal_table = table(S.t_history_s(:),S.T_ox_history_K(:),S.T_fuel_history_K(:), ...
    'VariableNames',{'time_s','lox_ullage_temperature_K','fuel_ullage_temperature_K'});
thermal_names = {'T_pt_history_K','T_wall_history_K','p_pt_history_pa', ...
    'm_pt_history_kg','m_ox_ullage_history_kg','m_fuel_ullage_history_kg'};
for i = 1:numel(thermal_names)
    value = S.(thermal_names{i});
    if numel(value) == height(R.thermal_table)
        R.thermal_table.(thermal_names{i}) = value(:);
    end
end
R.flow_table = table();
if numel(S.m_pt_history_kg) > 1
    % Flow is the change in stored gas over each actual integration interval.
    % Use interval midpoints, including any shorter final step at burnout.
    dt_s = diff(S.t_history_s(:));
    time_s = S.t_history_s(1:end-1)' + dt_s/2;
    bottle_out_kgs = -diff(S.m_pt_history_kg(:))./dt_s;
    lox_in_kgs = diff(S.m_ox_ullage_history_kg(:))./dt_s;
    fuel_in_kgs = diff(S.m_fuel_ullage_history_kg(:))./dt_s;
    rho_standard_kgm3 = P.standard_pressure_pa / ...
        ((C.r_universal_jmolk/P.pressurant_molar_mass_kgmol)*P.standard_temperature_k);
    scfm_per_kgs = C.M_TO_FT^3*60/rho_standard_kgm3;
    R.flow_table = table(time_s,bottle_out_kgs,lox_in_kgs,fuel_in_kgs, ...
        bottle_out_kgs*scfm_per_kgs,lox_in_kgs*scfm_per_kgs,fuel_in_kgs*scfm_per_kgs, ...
        'VariableNames',{'time_s','bottle_out_kgs','lox_in_kgs','fuel_in_kgs', ...
        'bottle_out_scfm','lox_in_scfm','fuel_in_scfm'});
    R.thermal_table.total_nitrogen_kg = S.m_pt_history_kg(:)+ ...
        S.m_ox_ullage_history_kg(:)+S.m_fuel_ullage_history_kg(:);
end
required_pa = max(P.p_op_ox_tank_pa,P.p_op_fuel_tank_pa);
if isfield(P,'p_pressurant_min_pa'), required_pa = P.p_pressurant_min_pa; end
minimum_pa = NaN;
if ~isempty(S.p_pt_history_pa), minimum_pa = min(S.p_pt_history_pa); end
R.constraints = table({'Stack length';'Liftoff TWR';'Minimum bottle pressure'}, ...
    [S.l_total_vehicle_m;S.twr_ratio;minimum_pa/C.PSI_TO_PA], ...
    [P.l_airframe_max_m;P.twr_minimum_ratio;required_pa/C.PSI_TO_PA], ...
    {'m, at most';'ratio, at least';'psia, at least'}, ...
    [S.l_total_vehicle_m<=P.l_airframe_max_m; S.twr_ratio>=P.twr_minimum_ratio; minimum_pa>=required_pa], ...
    'VariableNames',{'Constraint','Actual','Limit','Basis','Pass'});
R.constraints.Status = repmat({'Pass'},height(R.constraints),1);
R.constraints.Status(~R.constraints.Pass) = {'Fail'};
if isnan(minimum_pa), R.constraints.Status{3} = 'Not calculated'; end
R.constraints.Pass = [];
if isfield(P,'t_burn_max_s')
    cap_status = 'Pass';
    if P.t_burn_s > P.t_burn_max_s, cap_status = 'Fail'; end
    R.constraints(end+1,:) = {'Thermal duration cap',P.t_burn_s,P.t_burn_max_s,'s, at most',cap_status};
end
R.log = sprintf('%s\nCompleted %s / %s.\nLength and TWR checks are in Overview.\n', ...
    R.log,vehicle_name,R.completed_at);
progress('Updating result pages...');
end
