function R = runCase(vehicle_name, overrides, progress)
%{
---------------------------------------------------------------------------
runCase
  Runs the WHOLE model for one vehicle file and returns every result in one
  struct. The main script (LiquidFlightVehicle.m) and the UI both call this,
  so they always run exactly the same calculation.

  ORDER OF THE CALCULATION
    1. Inputs     getConstants, getInputs (typed inputs + overrides, then
                  every derived input), n2Load (nitrogen property model)
    2. Burn       solveBurnTime: longest burn meeting every limit
    3. Design     sizeVehicle for that burn, then simulatePressurization
                  for that burn (the "design run")
    4. What-if    (optional, P.run_past_limit_for_plots) tanks sized for
                  P.t_burn_max_s, simulated with the limits switched off,
                  so the plots show what happens if the burn continued
    5. Flight     simulateFlight for the design vehicle
    6. Checks     list of warnings for the report

  A run that finds no feasible burn does NOT throw an error: R.ok is false
  and R.message says why, so the UI can show it. Real input mistakes
  (unknown field, bad value, missing file) still stop with an error.

Inputs:
  vehicle_name - [char] File in Vehicles/ ('Scorpion', 'Sandbox', ...)
  overrides    - [struct, optional] Session edits {field: value}
  progress     - [function handle, optional] progress(message)

Output:
  R - [struct] ok, message, P, C, G, B (burn), S (sizing), T (design
      pressurization), T_whatif, S_whatif, F (flight), warnings (cell),
      run_time_s
---------------------------------------------------------------------------
%}
if nargin < 2, overrides = struct(); end
if nargin < 3 || isempty(progress), progress = @(msg) []; end
t_start = tic;

%% 1. Inputs and property model
progress('Loading inputs');
C = getConstants();
P = getInputs(vehicle_name, C, overrides);
progress('Loading nitrogen properties');
G = n2Load(P, C);
R = struct('ok', true, 'message', '', 'P', P, 'C', C, 'G', G, ...
           'B', [], 'S', [], 'T', [], 'S_whatif', [], 'T_whatif', [], 'F', [], 'warnings', {{}});

%% 2. Burn duration
B = solveBurnTime(P, C, G, progress);
R.B = B;
if ~B.ok
    R.ok = false;
    R.message = B.message;
    R.run_time_s = toc(t_start);
    return
end
P.t_burn_s = B.t_burn_s;
R.P = P;

%% 3. Design vehicle and its pressurization
progress('Sizing the design vehicle');
R.S = sizeVehicle(P, C, G);
progress('Simulating pressurization for the design burn');
R.T = simulatePressurization(R.S, P, C, G);

%% 4. What-if: keep burning to the cap with the limits off
if P.run_past_limit_for_plots
    progress(sprintf('What-if: tanks sized for %.1f s, limits off', P.t_burn_max_s));
    P_whatif = P;
    P_whatif.t_burn_s = P.t_burn_max_s;
    R.S_whatif = sizeVehicle(P_whatif, C, G);
    R.T_whatif = simulatePressurization(R.S_whatif, P_whatif, C, G, ...
                     struct('stop_at_limits', false, 't_end_s', P.t_burn_max_s));
end

%% 5. Flight
progress('Simulating flight');
R.F = simulateFlight(R.S, P, C);

%% 6. Checks for the report
R.warnings = collectWarnings(R, P, C);
R.run_time_s = toc(t_start);
progress(sprintf('Done in %.1f s', R.run_time_s));
end

% =========================================================================
function w = collectWarnings(R, P, C)
% Plain-language warnings shown at the end of the report and in the UI.
w = {};
S = R.S;  T = R.T;  B = R.B;
if S.twr_ratio < P.twr_minimum_ratio
    w{end+1} = sprintf('Liftoff TWR %.2f is below the minimum %.1f.', S.twr_ratio, P.twr_minimum_ratio);
end
if S.l_stack_limited_m > P.l_stack_max_m
    w{end+1} = sprintf('Stack length %.1f in exceeds the %.1f in limit.', ...
        S.l_stack_limited_m*C.M_TO_IN, P.l_stack_max_m*C.M_TO_IN);
end
if P.solve_burn_time && B.t_burn_s >= P.t_burn_max_s
    w{end+1} = sprintf('The burn reached the search cap (%.1f s): the true limit is longer. Raise t_burn_max_s.', P.t_burn_max_s);
end
if ~isinf(T.t_first_limit_s)
    w{end+1} = sprintf('Design run crossed a limit at %.2f s (%s).', T.t_first_limit_s, T.reason);
end
p_req_max = max(P.p_tank_required_ox_pa, P.p_tank_required_fuel_pa);
if P.p_regulator_lockup_pa - P.dp_check_valve_pa < p_req_max
    w{end+1} = 'Regulator lock-up minus check-valve drop is below the required tank pressure: no burn is possible.';
end
if strcmpi(P.regulator_model, 'chart') && P.p_tank_at_droop_limit_pa < p_req_max
    w{end+1} = sprintf(['At the regulator''s droop limit the tanks would sit at %.1f psia, below the required %.1f psia: ' ...
        'the tank-pressure limit is reached before the droop limit.'], ...
        P.p_tank_at_droop_limit_pa*C.PA_TO_PSI, p_req_max*C.PA_TO_PSI);
end
if P.p_regulator_lockup_pa > P.p_meop_pa
    w{end+1} = 'Regulator lock-up pressure is above tank MEOP.';
end
if T.summary.energy_error_frac > 1e-6 || T.summary.mass_error_kg > 1e-6
    w{end+1} = sprintf('Pressurization bookkeeping check failed (energy %.1e, mass %.1e kg). Report this.', ...
        T.summary.energy_error_frac, T.summary.mass_error_kg);
end
if ~R.F.reached_ground
    w{end+1} = 'Flight did not return to launch altitude before t_flight_max_s.';
end
if ~strcmpi(P.gas_model, 'real')
    w{end+1} = 'Ideal-gas nitrogen selected: results are for comparison only (real N2 is much denser when cold).';
end
end
