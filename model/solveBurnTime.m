function B = solveBurnTime(P, C, G, progress)
%{
---------------------------------------------------------------------------
solveBurnTime
  Finds the LONGEST burn that satisfies every limit, and says which limit
  sets it. Burn time is a result of the model, not an input.

  WHY THIS IS A SEARCH
    A longer burn at fixed engine flow needs more LOX and Jet-A. That makes
    the tanks longer and heavier (TWR and stack length get worse) and it
    makes the nitrogen sweep a larger ullage volume (the bottle runs out of
    pressure sooner relative to the burn). Each candidate burn has to be
    re-sized and, for the nitrogen, re-simulated.

  THE THREE LIMITS (each found on its own, so the report can show all three)
    1. TWR      liftoff TWR >= P.twr_minimum_ratio          (sizing only)
    2. Length   stack length (sections counted toward the
                limit) <= P.l_stack_max_m                   (sizing only)
    3. Gas      the nitrogen system holds both tanks at their required
                pressure, the regulator stays within its droop limit, and
                the bottle can still drive flow, for the WHOLE burn
                (time-stepping model, simulatePressurization)
    Final burn = min( t_TWR, t_length, t_gas, P.t_burn_max_s )

  HOW EACH LIMIT IS FOUND: BISECTION
    Each limit is a yes/no test that passes for short burns and fails for
    long ones. Bisection keeps an interval [t_pass, t_fail] and tests its
    midpoint, halving the interval each time, until it is shorter than
    P.burn_time_tolerance_s. The answer reported is t_pass (the longest burn
    actually shown to pass). Bisection needs only pass/fail answers and
    cannot overshoot, which matters because the gas test has small
    timestep-level noise.

    The gas test is the expensive one (one full pressurization run per
    test). To need fewer runs, the search starts from a quick ESTIMATE:
    size the tanks for P.t_burn_max_s, run the pressurization with limits
    on, and take the time the first limit is crossed. The ullage volume the
    gas must fill per second is set by the engine flow, not the tank size,
    so this estimate lands within a few hundredths of a second of the
    answer. The bracket is then built around it.

  SHORTEST POSSIBLE BURN
    A basic domed tank cannot hold less liquid than fits in its two heads.
    The search starts just above that burn (B.t_min_geometry_s).

Inputs:
  P, C     - [struct] Inputs and constants
  G        - [struct] Nitrogen property model (n2Load)
  progress - [function handle, optional] progress(message) for the UI

Output:
  B - [struct] Burn solution. Main fields:
        ok                 - [logical] false if no burn satisfies the limits
        message            - [char] Why not, when ok is false
        t_burn_s           - [s] Chosen burn
        limiting_constraint- [char] Which limit set t_burn_s
        t_max_twr_s, t_max_length_s, t_max_gas_s - [s] Each limit alone
                             (Inf when the limit is not reached below the cap)
        t_gas_estimate_s   - [s] Quick estimate (tanks sized at the cap)
        gas_limit_reason   - [char] Which gas limit ends the longest burn
        n_gas_runs         - [count] Pressurization runs used
---------------------------------------------------------------------------
%}
if nargin < 4 || isempty(progress), progress = @(msg) []; end

validateattributes(P.t_burn_max_s,          {'numeric'}, {'scalar','real','finite','positive'}, '', 't_burn_max_s');
validateattributes(P.burn_time_tolerance_s, {'numeric'}, {'scalar','real','finite','positive'}, '', 'burn_time_tolerance_s');

B.ok = true;
B.message = '';
B.t_cap_s = P.t_burn_max_s;
B.tolerance_s = P.burn_time_tolerance_s;
B.n_gas_runs = 0;
B.gas_limit_reason = '';
B.t_burn_s = NaN;  B.t_max_twr_s = NaN;  B.t_max_length_s = NaN;
B.t_max_gas_s = NaN;  B.t_gas_estimate_s = NaN;  B.limiting_constraint = '';

%% 0. Burn typed by the user (no search)
if ~P.solve_burn_time
    validateattributes(P.t_burn_s, {'numeric'}, {'scalar','real','finite','positive'}, '', 't_burn_s');
    B.t_burn_s = P.t_burn_s;
    B.limiting_constraint = 'Typed by user (solve_burn_time = false)';
    B.t_min_geometry_s = minimumBurnForTanks(P, C, G);
    return
end

%% 1. Shortest burn the domed tanks can hold
t_min_s = minimumBurnForTanks(P, C, G);
B.t_min_geometry_s = t_min_s;
t_low_s = t_min_s + P.burn_time_tolerance_s;     % [s] Lowest burn tested
if t_low_s >= P.t_burn_max_s
    B = failed(B, 'The burn cap is shorter than the shortest burn the tank heads allow.');
    return
end

%% 2. Liftoff TWR limit (sizing only, cheap)
progress('Burn search: TWR limit');
twr_pass = @(t_s) sizeAt(P, C, G, t_s).twr_ratio >= P.twr_minimum_ratio;
B.t_max_twr_s = longestPassing(twr_pass, t_low_s, P.t_burn_max_s, P.burn_time_tolerance_s);

%% 3. Stack length limit (sizing only, cheap)
progress('Burn search: stack length limit');
length_pass = @(t_s) sizeAt(P, C, G, t_s).l_stack_limited_m <= P.l_stack_max_m;
B.t_max_length_s = longestPassing(length_pass, t_low_s, P.t_burn_max_s, P.burn_time_tolerance_s);

%% 4. Pressurant (gas) limit (time-stepping model, expensive)
% 4.1 Quick estimate: tanks sized for the cap, first limit crossing.
progress('Burn search: pressurant estimate');
S_cap = sizeAt(P, C, G, P.t_burn_max_s);
T_cap = simulatePressurization(S_cap, setBurn(P, P.t_burn_max_s), C, G);
B.n_gas_runs = 1;
B.t_gas_estimate_s = T_cap.t_first_limit_s;          % Inf if no limit before the cap

% 4.2 Bracket around the estimate, then bisect on the full test.
if isinf(B.t_gas_estimate_s) && gasPasses(P, C, G, P.t_burn_max_s)
    B.t_max_gas_s = Inf;                              % Gas never limits below the cap
    B.n_gas_runs = B.n_gas_runs + 1;
else
    t_guess_s = min(max(B.t_gas_estimate_s, t_low_s), P.t_burn_max_s);
    step_s = 0.25;                                    % [s] First bracket half-width
    [ok_guess, ~] = gasPasses(P, C, G, t_guess_s);  B.n_gas_runs = B.n_gas_runs + 1;
    if ok_guess
        t_pass_s = t_guess_s;  t_fail_s = NaN;
        while isnan(t_fail_s)                         % Walk up until a burn fails
            t_try_s = min(t_pass_s + step_s, P.t_burn_max_s);
            progress(sprintf('Burn search: pressurant, trying %.2f s', t_try_s));
            ok_try = gasPasses(P, C, G, t_try_s);  B.n_gas_runs = B.n_gas_runs + 1;
            if ok_try
                t_pass_s = t_try_s;
                if t_try_s >= P.t_burn_max_s, break, end   % Passes all the way to the cap
            else
                t_fail_s = t_try_s;
            end
            step_s = 2 * step_s;
        end
    else
        t_fail_s = t_guess_s;  t_pass_s = NaN;
        while isnan(t_pass_s)                         % Walk down until a burn passes
            t_try_s = max(t_fail_s - step_s, t_low_s);
            progress(sprintf('Burn search: pressurant, trying %.2f s', t_try_s));
            ok_try = gasPasses(P, C, G, t_try_s);  B.n_gas_runs = B.n_gas_runs + 1;
            if ok_try
                t_pass_s = t_try_s;
            elseif t_try_s <= t_low_s
                break                                 % Fails even at the shortest burn
            else
                t_fail_s = t_try_s;
            end
            step_s = 2 * step_s;
        end
    end

    if isnan(t_pass_s)
        B.t_max_gas_s = 0;
    elseif isnan(t_fail_s)
        B.t_max_gas_s = Inf;
    else
        while (t_fail_s - t_pass_s) > P.burn_time_tolerance_s     % Bisection
            t_mid_s = 0.5 * (t_pass_s + t_fail_s);
            progress(sprintf('Burn search: pressurant, bracket %.3f-%.3f s', t_pass_s, t_fail_s));
            ok_mid = gasPasses(P, C, G, t_mid_s);  B.n_gas_runs = B.n_gas_runs + 1;
            if ok_mid, t_pass_s = t_mid_s; else, t_fail_s = t_mid_s; end
        end
        B.t_max_gas_s = t_pass_s;
        [~, T_fail] = gasPasses(P, C, G, t_fail_s);  B.n_gas_runs = B.n_gas_runs + 1;
        B.gas_limit_reason = T_fail.reason;            % What stops the next-longer burn
    end
end

%% 5. Combine
limits_s = [B.t_max_twr_s, B.t_max_length_s, B.t_max_gas_s, P.t_burn_max_s];
names    = {'Liftoff TWR', 'Stack length', 'Pressurant system', 'Burn cap (t_burn_max_s)'};
[t_burn_s, i_min] = min(limits_s);
B.limiting_constraint = names{i_min};
if i_min == 3 && ~isempty(B.gas_limit_reason)
    B.limiting_constraint = sprintf('Pressurant system (%s)', B.gas_limit_reason);
end
if t_burn_s < t_low_s
    B = failed(B, sprintf('No burn satisfies every limit: %s fails even at %.2f s.', names{i_min}, t_low_s));
    B.t_burn_s = NaN;
    return
end
B.t_burn_s = t_burn_s;
progress(sprintf('Burn solved: %.2f s (%s)', t_burn_s, B.limiting_constraint));
end

% =========================================================================
% Local helpers
% =========================================================================
function t_pass_s = longestPassing(passes, t_low_s, t_high_s, tol_s)
% Longest t in [t_low, t_high] for which passes(t) is true, by bisection.
% Returns Inf if t_high passes (limit not reached below the cap) and 0 if
% even t_low fails.
if passes(t_high_s), t_pass_s = Inf; return, end
if ~passes(t_low_s), t_pass_s = 0;   return, end
t_pass_s = t_low_s;  t_fail_s = t_high_s;
while (t_fail_s - t_pass_s) > tol_s
    t_mid_s = 0.5 * (t_pass_s + t_fail_s);
    if passes(t_mid_s), t_pass_s = t_mid_s; else, t_fail_s = t_mid_s; end
end
end

function [ok, T] = gasPasses(P, C, G, t_s)
% Full gas test: size for t_s, simulate the burn with limits on, and pass
% only if no limit is crossed before t_s.
P = setBurn(P, t_s);
S = sizeVehicle(P, C, G);
T = simulatePressurization(S, P, C, G);
ok = isinf(T.t_first_limit_s);
end

function S = sizeAt(P, C, G, t_s)
% Sizing for burn t_s (no time stepping).
S = sizeVehicle(setBurn(P, t_s), C, G);
end

function P = setBurn(P, t_s)
P.t_burn_s = t_s;
end

function t_min_s = minimumBurnForTanks(P, C, G)
% Burn whose liquid exactly fills the two tank heads (cylinder length 0),
% for whichever tank reaches that point last. The heads depend only on the
% diameter and wall, so size once at the cap and read the head volume.
S = sizeAt(P, C, G, P.t_burn_max_s);
t_ox_s   = S.ox.v_heads_m3   * (1 - P.ullage_fraction_ox)   * P.ox_density_kgm3 ...
           * (1 - P.residual_fraction) / S.m_dot_ox_kgs;
t_fuel_s = S.fuel.v_heads_m3 * (1 - P.ullage_fraction_fuel) * P.fuel_density_kgm3 ...
           * (1 - P.residual_fraction) / S.m_dot_fuel_kgs;
t_min_s = max(t_ox_s, t_fuel_s);
end

function B = failed(B, message)
B.ok = false;
B.message = message;
B.limiting_constraint = 'None (no feasible burn)';
end
