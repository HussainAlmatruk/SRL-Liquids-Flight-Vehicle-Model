function [n_pass, n_fail] = runModelTests(quick)
%{
---------------------------------------------------------------------------
runModelTests
  Checks that the model gives the right answer for cases where the right
  answer is known, and that its numerics behave. Run it after any change:

      >> cd tests; runModelTests          % full set (a few minutes)
      >> runModelTests(true)              % skip the slow burn searches

  Runs in MATLAB and in GNU Octave (no toolboxes).

  WHAT IS CHECKED
    1. Nitrogen table vs the reference equation of state (CoolProp values
       typed below, computed 2026-11-26 with CoolProp 8.0.0)
    2. Regulator chart reading against fixed reference values
    3. Atmosphere vs U.S. Standard Atmosphere 1976 table values
    4. Root finder on a function with a known root
    5. OLD-MODEL LIMIT: in ideal-gas / perfect-regulator / no-wall mode the
       new pressurization model must reproduce the old V3 model
       (tests/legacy/calcPressurantThermalV3.m) to within 1%
    6. Bookkeeping: energy and mass ledgers close for the full model
    7. Timestep: halving dt changes the pressurant-limited burn < 0.05 s
    8. Direction checks: making a limit tighter never lengthens the burn
    9. Regression: Scorpion results have not moved since the last review
       (update these numbers ON PURPOSE when the inputs change)
   10. Whole runs: Sandbox and Scorpion run end to end (not in quick mode)

Output: number of passed and failed checks (also printed)
---------------------------------------------------------------------------
%}
if nargin < 1, quick = false; end
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'model'), fullfile(root, 'output'), fullfile(root, 'Vehicles'), ...
        fullfile(root, 'Regulators'), fullfile(root, 'tests', 'legacy'));
results = {};   % rows: {name, passed, detail}

C = getConstants();
P = getInputs('Scorpion', C);
G = n2Load(P, C);
psi = C.PSI_TO_PA;

%% 1. Nitrogen properties vs CoolProp (Span et al. 2000 EOS)
ref = [4500*psi + 101325, 294, 309.6856;    % Bottle fill
       1000*psi + 101325, 193, 143.6250;    % Bottle late in the burn
        550*psi,           90, 757.9162;    % Liquid-like ullage gas next to LOX
        550*psi,          200,  69.1823];   % Warm ullage gas
for k = 1:size(ref, 1)
    rho = n2FromPT(ref(k,1), ref(k,2), G);
    results(end+1,:) = check(sprintf('N2 density %.0f psia, %.0f K', ref(k,1)/psi, ref(k,2)), ...
                             relErr(rho, ref(k,3)) < 1e-3, sprintf('%.4f vs %.4f kg/m^3', rho, ref(k,3)));
end
[~, h_fill] = n2FromPT(4500*psi + 101325, 294, G);
T_jt = n2FromPH(550*psi, h_fill, G);
results(end+1,:) = check('Joule-Thomson: 4500 psig/294 K throttled to 550 psia', abs(T_jt - 264.831) < 0.2, ...
                         sprintf('%.3f K vs 264.831 K', T_jt));
[rho_b, ~, u_b] = n2FromPT(7.69338e6, 200, G);
[T_back, p_back] = n2FromRhoU(rho_b, u_b, G);
results(end+1,:) = check('Round trip (p,T) -> (rho,u) -> (T,p)', abs(T_back - 200) < 0.05 && relErr(p_back, 7.69338e6) < 1e-3, ...
                         sprintf('T %.3f K, p %.0f Pa', T_back, p_back));

%% 2. Regulator chart
Rg = AE873D();
q1 = regulatorChartFlow(970, 594, Rg);  q2 = regulatorChartFlow(1000, 594, Rg);
results(end+1,:) = check('AE 873-D chart flow at 10% droop (970 / 1000 psig inlet)', ...
                         abs(q1 - 317.59) < 0.05 && abs(q2 - 330.63) < 0.05, sprintf('%.2f, %.2f scfm', q1, q2));
reg = regulatorOutlet(P.p_storage_pressurant_pa, 0, P, C);
results(end+1,:) = check('Regulator at zero flow sits at lock-up (+ supply effect)', ...
                         reg.droop == 0 && reg.p_out_pa >= P.p_regulator_lockup_pa, ...
                         sprintf('%.2f psia', reg.p_out_pa/psi));

%% 3. Atmosphere
[T_isa, ~, p_isa, rho_isa] = isaAtmosphere([0 11000 20000]);
results(end+1,:) = check('ISA at 0 / 11 / 20 km', ...
    max(abs(p_isa - [101325 22632.06 5474.89]) ./ [101325 22632.06 5474.89]) < 1e-4 && ...
    abs(T_isa(2) - 216.65) < 1e-9 && abs(rho_isa(1) - 1.2250) < 1e-4, sprintf('p = %.1f, %.1f, %.1f Pa', p_isa));

%% 4. Root finder
f = @(x) x.^3 - 2*x - 5;                    % Root 2.0945514815423265 (Newton's classic example)
x = findRootBracketed(f, 2, 3, f(2), f(3), 1e-12);
results(end+1,:) = check('Illinois root finder', abs(x - 2.0945514815423265) < 1e-10, sprintf('%.12f', x));

%% 5. Old-model limit (V3)
results(end+1,:) = legacyComparison(C);

%% 6. Ledgers on the full model
P10 = P;  P10.t_burn_s = 10;
S10 = sizeVehicle(P10, C, G);
T10 = simulatePressurization(S10, P10, C, G);
results(end+1,:) = check('Energy ledger closes (full real-gas model)', T10.summary.energy_error_frac < 1e-9, ...
                         sprintf('%.1e', T10.summary.energy_error_frac));
results(end+1,:) = check('Mass ledger closes (full real-gas model)', T10.summary.mass_error_kg < 1e-9, ...
                         sprintf('%.1e kg', T10.summary.mass_error_kg));
results(end+1,:) = check('Collapse factor > 1 for LOX (cold tank chills the gas)', T10.summary.collapse_factor(1) > 1, ...
                         sprintf('%.3f', T10.summary.collapse_factor(1)));

%% 7. Timestep
t_a = gasEstimate(P, C, G, struct('dt_thermal_s', 0.05));
t_b = gasEstimate(P, C, G, struct('dt_thermal_s', 0.025));
results(end+1,:) = check('Halving dt moves the pressurant-limited burn < 0.05 s', abs(t_a - t_b) < 0.05, ...
                         sprintf('%.3f s (dt 0.05) vs %.3f s (dt 0.025)', t_a, t_b));

%% 8. Direction checks (tighter limit -> never a longer burn)
t_base = t_a;
t_margin = gasEstimate(P, C, G, struct('dp_tank_margin_pa', P.dp_tank_margin_pa + 10*psi));
results(end+1,:) = check('More required tank pressure -> shorter or equal burn', t_margin <= t_base + 1e-9, ...
                         sprintf('%.3f s vs %.3f s', t_margin, t_base));
t_droop = gasEstimate(P, C, G, struct('regulator_name', 'AE873D'), 0.08);
results(end+1,:) = check('Tighter droop limit (8%) -> shorter or equal burn', t_droop <= t_base + 1e-9, ...
                         sprintf('%.3f s vs %.3f s', t_droop, t_base));
t_fill = gasEstimate(P, C, G, struct('p_storage_gauge_pa', 4000*psi));
results(end+1,:) = check('Lower bottle fill -> shorter or equal burn', t_fill <= t_base + 1e-9, ...
                         sprintf('%.3f s vs %.3f s', t_fill, t_base));
S_a = sizeVehicle(setField(P, 't_burn_s', 8), C, G);  S_b = sizeVehicle(setField(P, 't_burn_s', 12), C, G);
results(end+1,:) = check('Longer burn -> heavier, longer vehicle, lower TWR', ...
    S_b.m_total_kg > S_a.m_total_kg && S_b.l_stack_limited_m > S_a.l_stack_limited_m && S_b.twr_ratio < S_a.twr_ratio, ...
    sprintf('TWR %.2f -> %.2f', S_a.twr_ratio, S_b.twr_ratio));

%% 9. Regression (Scorpion inputs of 2026-11-26)
results(end+1,:) = check('Regression: pressurant estimate 10.34 s', abs(t_base - 10.34) < 0.03, sprintf('%.3f s', t_base));
S_r = sizeVehicle(setField(P, 't_burn_s', 10.31), C, G);
results(end+1,:) = check('Regression: liftoff mass at 10.31 s = 79.55 kg', abs(S_r.m_total_kg - 79.55) < 0.02, ...
                         sprintf('%.3f kg', S_r.m_total_kg));
results(end+1,:) = check('Regression: required tank pressure 526.8 / 546.2 psia', ...
    abs(P.p_tank_required_ox_pa/psi - 526.8) < 0.05 && abs(P.p_tank_required_fuel_pa/psi - 546.2) < 0.05, ...
    sprintf('%.2f / %.2f psia', P.p_tank_required_ox_pa/psi, P.p_tank_required_fuel_pa/psi));

%% 10. Whole runs
if ~quick
    R_sb = runCase('Sandbox');
    results(end+1,:) = check('Sandbox runs end to end', R_sb.ok, sprintf('burn %.2f s (%s)', R_sb.B.t_burn_s, R_sb.B.limiting_constraint));
    R_sc = runCase('Scorpion');
    results(end+1,:) = check('Scorpion runs end to end; burn 10.31 s', R_sc.ok && abs(R_sc.B.t_burn_s - 10.31) < 0.03, ...
                             sprintf('burn %.3f s (%s)', R_sc.B.t_burn_s, R_sc.B.limiting_constraint));
    results(end+1,:) = check('Burn search result passes; estimate is close', ...
        abs(R_sc.B.t_gas_estimate_s - R_sc.B.t_max_gas_s) < 0.1 && isinf(R_sc.T.t_first_limit_s), ...
        sprintf('estimate %.3f s, search %.3f s', R_sc.B.t_gas_estimate_s, R_sc.B.t_max_gas_s));
    results(end+1,:) = check('Flight liftoff thrust equals sizing thrust', ...
        abs(R_sc.F.thrust_n(1) - R_sc.P.f_thrust_n) < 1e-6 * R_sc.P.f_thrust_n, ...
        sprintf('%.3f N vs %.3f N', R_sc.F.thrust_n(1), R_sc.P.f_thrust_n));
end

%% Report
n_pass = sum(cell2mat(results(:,2)));
n_fail = size(results, 1) - n_pass;
fprintf('\n%-62s %s\n', 'CHECK', 'RESULT');
for k = 1:size(results, 1)
    if results{k,2}, tag = 'PASS'; else, tag = '** FAIL **'; end
    fprintf('%-62s %-10s %s\n', results{k,1}, tag, results{k,3});
end
fprintf('\n%d passed, %d failed\n', n_pass, n_fail);
end

% =========================================================================
function row = check(name, passed, detail)
row = {name, logical(passed), detail};
end

function e = relErr(a, b)
e = abs(a - b) / abs(b);
end

function P = setField(P, name, value)
P.(name) = value;
end

function t_s = gasEstimate(P, C, G, edits, droop_limit)
% Pressurant-limited burn, quick estimate (tanks sized at the cap, first
% limit crossing). Typed-input edits are re-derived through getInputs.
P2 = getInputs('Scorpion', C, edits);
if nargin >= 5, P2.regulator.droop_limit = droop_limit; end
P2.t_burn_s = P2.t_burn_max_s;
S = sizeVehicle(P2, C, G);
T = simulatePressurization(S, P2, C, G);
t_s = min(T.t_first_limit_s, P2.t_burn_max_s);
end

function row = legacyComparison(C)
% New model in the old model's physics vs the old V3 model itself.
% Same physics on both sides: ideal gas, constant cp; tank pressure held
% exactly constant (perfect regulator, no check-valve drop); ullage starts
% at the liquid temperature; heat only from the liquid surface; bottle
% blows down adiabatically except for its lumped wall.
P = getInputs('Sandbox', C, struct('dp_check_valve_pa', 0));
G = n2Load(P, C);
P.t_burn_s = 8;
S = sizeVehicle(P, C, G);
T = simulatePressurization(S, P, C, G, struct('stop_at_limits', false));

L = P;                                       % Inputs in the old field names
L.cv_n2_jkgk = P.cp_n2_jkgk - G.R_jkgk;
L.h_convection_ox_wm2k   = P.h_ullage_surface_ox_wm2k;
L.h_convection_fuel_wm2k = P.h_ullage_surface_fuel_wm2k;
L.p_op_ox_tank_pa   = P.p_regulator_lockup_pa;
L.p_op_fuel_tank_pa = P.p_regulator_lockup_pa;
L.use_blowdown_model = true;  L.use_cots_tank = true;
L.quiet_thermal_checks = true;  L.solve_burn_time = true;
L.material_allowable_stress_pressurant_pa = 1;  L.material_density_pressurant_kgm3 = 1;   % Unused (COTS)
[~, ~, ~, m_ox_old, m_fuel_old, ~, ~, ~, ~, ~, p_pt_old, m_pt_old] = calcPressurantThermalV3( ...
    S.ox.v_total_m3, S.fuel.v_total_m3, S.m_dot_ox_kgs, S.m_dot_fuel_kgs, ...
    S.ox.t_wall_m, S.fuel.t_wall_m, S.ox.d_outer_m, S.fuel.d_outer_m, L, C);

err = [relErr(T.m_ullage_kg(1,end), m_ox_old), relErr(T.m_ullage_kg(2,end), m_fuel_old), ...
       relErr(T.m_bottle_kg(end), m_pt_old(end)), relErr(T.p_bottle_pa(end), p_pt_old(end))];
row = check('Old-model limit: matches V3 within 1% (ullage N2, bottle N2 and p)', max(err) < 0.01, ...
            sprintf('max difference %.3f%%', 100*max(err)));
end
