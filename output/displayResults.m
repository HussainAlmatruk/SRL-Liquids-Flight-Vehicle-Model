function displayResults(R)
%{
---------------------------------------------------------------------------
displayResults
  Prints the run report to the command window, in the order a reviewer
  would ask for it:

    0. Placeholder inputs (printed first so they cannot be missed)
    1. Run header and model settings
    2. Burn duration: the answer and every limit
    3. Feed pressure budget (required tank pressures)
    4. Regulator and pressurization summary for the design burn
    5. Tanks, bottle and stack
    6. Mass budget and static performance
    7. Flight
    8. Warnings

Input:  R - [struct] Result of runCase
Output: none (prints)
---------------------------------------------------------------------------
%}
P = R.P;  C = R.C;  psi = C.PA_TO_PSI;  in = C.M_TO_IN;
line = repmat('=', 1, 72);

%% 0. Placeholders
printPlaceholders(P);

%% 1. Header
fprintf('\n%s\n  LIQUID FLIGHT VEHICLE MODEL - %s\n  Vehicle file: Vehicles/%s.m\n%s\n', ...
        line, P.vehicle_title, P.vehicle_name, line);
fprintf('  Nitrogen properties:   %s\n', gasLabel(P, R.G));
fprintf('  Regulator:             %s (%s model)\n', P.regulator.name, P.regulator_model);
fprintf('  Tank wall heat:        %s (%d bands per tank)\n', onOff(P.include_tank_wall_heat), P.n_wall_bands);
fprintf('  Pre-press source:      %s\n', P.prepress_source);
fprintf('  Pressurization step:   %.3f s;  burn search resolution %.3f s\n', P.dt_thermal_s, P.burn_time_tolerance_s);

if ~R.ok
    fprintf('\n  NO FEASIBLE BURN: %s\n%s\n', R.message, line);
    return
end
B = R.B;  S = R.S;  T = R.T;  F = R.F;

%% 2. Burn
fprintf('\n--- 2. Burn Duration ---\n');
fprintf('  Burn:                     %8.2f s\n', B.t_burn_s);
fprintf('  Set by:                   %s\n', B.limiting_constraint);
fprintf('  Longest burn allowed by each limit (tanks re-sized for every burn):\n');
fprintf('    Liftoff TWR >= %.1f:      %s\n', P.twr_minimum_ratio, limitText(B.t_max_twr_s, B.t_cap_s));
fprintf('    Stack <= %.0f in:        %s\n', P.l_stack_max_m*in, limitText(B.t_max_length_s, B.t_cap_s));
fprintf('    Pressurant system:      %s\n', limitText(B.t_max_gas_s, B.t_cap_s));
if P.solve_burn_time
    fprintf('    (quick pressurant estimate %.2f s; %d pressurization runs)\n', B.t_gas_estimate_s, B.n_gas_runs);
end
fprintf('  Shortest burn the tank heads allow: %.2f s\n', B.t_min_geometry_s);

%% 3. Feed budget
fprintf('\n--- 3. Required Tank Pressure (feed budget) ---\n');
fb = P.feed_budget;
fprintf('  %-36s %9s %9s\n', '', 'LOX', 'Jet-A');
for k = 1:numel(fb.term)
    fprintf('  %-36s %9.1f %9.1f\n', fb.term{k}, fb.lox_psi(k), fb.fuel_psi(k));
end

%% 4. Regulator and pressurization
fprintf('\n--- 4. Pressurization (design burn) ---\n');
fprintf('  Regulator lock-up:        %8.1f psia; check valves %.1f psi\n', ...
        P.p_regulator_lockup_pa*psi, P.dp_check_valve_pa*psi);
if strcmpi(P.regulator_model, 'chart')
    fprintf('  Tank pressure at the %2.0f%% droop limit: %6.1f psia\n', 100*P.regulator.droop_limit, P.p_tank_at_droop_limit_pa*psi);
end
sm = T.summary;
fprintf('  Bottle fill:              %8.1f psia at %.1f K -> %.3f kg N2\n', ...
        P.p_storage_pressurant_pa*psi, P.pressurant_fill_temp_k, S.n2.m_bottle_fill_kg);
fprintf('  Bottle at burnout:        %8.1f psia, %.1f K, %.3f kg left\n', ...
        sm.p_bottle_end_pa*psi, sm.T_bottle_end_K, sm.m_bottle_end_kg);
fprintf('  Nitrogen used from bottle: %7.3f kg (LOX %.3f, Jet-A %.3f)\n', sm.m_used_kg, sm.m_supplied_kg(1), sm.m_supplied_kg(2));
fprintf('  Collapse factor:          %8.3f LOX, %.3f Jet-A\n', sm.collapse_factor(1), sm.collapse_factor(2));
fprintf('     (gas supplied / gas that would fill the swept volume at outlet temperature)\n');
fprintf('  Peak droop:               %8.2f %%\n', 100*sm.droop_max);
fprintf('  Coldest regulator outlet: %8.1f K (Joule-Thomson cooling)\n', sm.T_reg_out_min_K);
fprintf('  Ullage gas at burnout:    %8.1f K LOX, %.1f K Jet-A\n', T.T_ullage_K(1,end), T.T_ullage_K(2,end));
fprintf('  Bookkeeping check:        energy error %.1e (fraction), mass error %.1e kg\n', ...
        sm.energy_error_frac, sm.mass_error_kg);
if ~isempty(R.T_whatif)
    L = R.T_whatif.limits;
    fprintf('  What-if (tanks for %.0f s, limits off): droop %s, LOX %s, Jet-A %s, bottle %s\n', ...
        P.t_burn_max_s, timeText(L.droop_s), timeText(L.lox_pressure_s), timeText(L.fuel_pressure_s), timeText(L.bottle_s));
end

%% 5. Tanks, bottle, stack
fprintf('\n--- 5. Tanks and Stack ---\n');
fprintf('  %-22s %10s %10s\n', '', 'LOX', 'Jet-A');
fprintf('  %-22s %10.2f %10.2f\n', 'Liquid loaded [kg]', S.m_ox_kg, S.m_fuel_kg);
fprintf('  %-22s %10.2f %10.2f\n', 'Liquid volume [L]', S.v_ox_m3*1000, S.v_fuel_m3*1000);
fprintf('  %-22s %10.2f %10.2f\n', 'Tank volume [L]', S.ox.v_total_m3*1000, S.fuel.v_total_m3*1000);
fprintf('  %-22s %10.3f %10.3f\n', 'Wall [in]', S.ox.t_wall_m*in, S.fuel.t_wall_m*in);
fprintf('  %-22s %10.2f %10.2f\n', 'Length [in]', S.ox.l_total_m*in, S.fuel.l_total_m*in);
fprintf('  %-22s %10.2f %10.2f\n', 'Empty mass [kg]', S.ox.m_empty_kg, S.fuel.m_empty_kg);
fprintf('  Tank mass source:  LOX %s, Jet-A %s\n', S.ox.mass_source, S.fuel.mass_source);
fprintf('  N2 bottle: %s, %.2f L, %.2f kg empty, %.1f in long\n', ...
        S.bottle.name, S.bottle.v_internal_m3*1000, S.bottle.m_empty_kg, S.bottle.l_total_m*in);
fprintf('  Stack (bottom to top):\n');
st = S.stack;
for k = 1:numel(st.section)
    mark = ' ';  if st.in_limit(k), mark = '*'; end
    fprintf('    %s %-15s %7.2f in   (%6.1f - %6.1f in)\n', mark, st.section{k}, ...
            st.length_m(k)*in, st.bottom_m(k)*in, st.top_m(k)*in);
end
fprintf('  * counts toward the limit: %.1f in of %.0f in allowed;  whole vehicle %.1f in\n', ...
        S.l_stack_limited_m*in, P.l_stack_max_m*in, S.l_vehicle_total_m*in);

%% 6. Mass and performance
fprintf('\n--- 6. Mass Budget ---\n');
m = S.mass;
items = {'LOX tank', m.lox_tank_kg; 'Jet-A tank', m.fuel_tank_kg; 'N2 bottle (with valve)', m.n2_bottle_kg; ...
         'LOX', m.lox_kg; 'Jet-A', m.fuel_kg; 'Nitrogen (bottle + ullages)', m.nitrogen_kg; ...
         'Misc + plumbing', m.misc_plumbing_kg; 'Added dry mass', m.added_kg};
for k = 1:size(items,1)
    fprintf('  %-30s %8.2f kg\n', items{k,1}, items{k,2});
end
fprintf('  %-30s %8.2f kg\n  %-30s %8.2f kg\n', 'LIFTOFF', S.m_total_kg, 'BURNOUT', S.m_final_kg);
fprintf('  Liftoff thrust:  %.1f N (%.1f lbf);  Isp %.1f s\n', P.f_thrust_n, P.f_thrust_n*C.N_TO_LBF, P.i_sp_s);
fprintf('  Liftoff TWR:     %.2f (minimum %.1f)\n', S.twr_ratio, P.twr_minimum_ratio);
fprintf('  Ideal delta-V:   %.0f m/s\n', S.delta_v_ms);

%% 7. Flight
fprintf('\n--- 7. Flight (1-D vertical, no wind) ---\n');
fprintf('  Apogee:           %8.0f ft AGL (%.0f m) at %.1f s\n', F.h_max_m*C.M_TO_FT, F.h_max_m, F.t_apogee_s);
fprintf('  Tower exit speed: %8.1f m/s (%.0f ft tower)\n', F.v_tower_exit_ms, P.l_launch_tower_m*C.M_TO_FT);
fprintf('  Burnout speed:    %8.1f m/s;  max Mach %.2f\n', F.v_burnout_ms, F.mach_max);
fprintf('  Max dynamic pressure: %.1f kPa;  max drag %.0f N\n', F.maxq_pa/1000, F.f_drag_max_n);

%% 8. Warnings
if ~isempty(R.warnings)
    fprintf('\n!!! WARNINGS !!!\n');
    for k = 1:numel(R.warnings)
        fprintf('  - %s\n', R.warnings{k});
    end
end
fprintf('%s\n  Run time %.1f s\n%s\n', line, R.run_time_s, line);
end

% =========================================================================
function printPlaceholders(P)
% The inputs that are still guesses, printed before any result.
fprintf('\n*** PLACEHOLDER INPUTS (results depend on these guesses) ***\n');
for k = 1:size(P.placeholder_inputs, 1)
    f = P.placeholder_inputs{k,1};
    v = P.(f);
    if isnumeric(v) || islogical(v), v = num2str(v); end
    fprintf('  %-30s = %-12s %s\n', f, v, P.placeholder_inputs{k,2});
end
end

function txt = limitText(t_s, cap_s)
if isinf(t_s),     txt = sprintf('> %.1f s (not reached below the cap)', cap_s);
elseif isnan(t_s), txt = 'not searched';
else,              txt = sprintf('%.2f s', t_s);
end
end

function txt = timeText(t_s)
if isnan(t_s), txt = 'not reached'; else, txt = sprintf('%.2f s', t_s); end
end

function txt = onOff(flag)
if flag, txt = 'on'; else, txt = 'off'; end
end

function txt = gasLabel(P, G)
if strcmpi(P.gas_model, 'real')
    txt = sprintf('real gas (table: %s)', G.meta.source);
else
    txt = 'ideal gas (comparison only)';
end
end
