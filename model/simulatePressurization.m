function T = simulatePressurization(S, P, C, G, opts)
%{
---------------------------------------------------------------------------
simulatePressurization
  Time-steps the coupled nitrogen system during the burn:

     bottle  --(regulator)-->  check valves  -->  LOX ullage
                                             -->  Jet-A ullage

  EACH TIMESTEP, IN ORDER
    1. Bottle state from its mass and internal energy (fixed volume):
          rho_b = m_b / V_b,  u_b = U_b / m_b  ->  T_b, p_b  (n2FromRhoU)
          h_b = u_b + p_b / rho_b
    2-4. Regulator and ullages, solved TOGETHER (coupledRegulatorStep):
       the regulator outlet pressure depends on the flow (droop), and the
       flow depends on the outlet pressure (each ullage takes whatever gas
       holds it at p_out minus the check-valve drop, from ullageStep).
       The outlet pressure that satisfies both is found with
       findRootBracketed (Illinois method):
          p_out = p_reg( q_LOX(p_out) + q_JetA(p_out) )
       An earlier version used the previous step's flow for the droop;
       that one-step lag made the flow oscillate on and off, so the
       consistent solve is used instead. The outlet temperature follows
       from throttling at constant enthalpy, (p_out, h_b): real nitrogen
       cools here (Joule-Thomson effect); an ideal gas would not.
    5. Bottle loses the gas supplied to both tanks at its own enthalpy and
       gains heat from its wall (one lumped wall temperature):
          U_b = U_b - dm_out*h_b + Q_b,   Q_b = h_bw*A_b*(T_wall - T_b)*dt
          T_wall decreases by Q_b / (m_wall * c_wall)
    6. Limits are checked (below). The first time each one is crossed is
       recorded.

  LIMITS (any one ends a design burn)
    - Regulator droop above the chart's limit (10% for the AE 873-D).
      The chart describes nothing beyond it.
    - Bottle can no longer drive flow (bottle pressure at the outlet
      pressure, or at outlet + margin for the 'ideal' regulator).
    - Either tank below its required pressure from the feed budget.

  WHAT-IF MODE (opts.stop_at_limits = false)
    Keeps going past the limits, until t_end or until the bottle can no
    longer push gas at all, so the plots show what would happen if the
    burn continued. Droop past the chart's 10% is EXTRAPOLATED with the
    same law and is labelled as such in the plots.

Inputs:
  S    - [struct] Sizing for the burn (sizeVehicle)
  P, C - [struct] Inputs and constants
  G    - [struct] Nitrogen property model (n2Load)
  opts - [struct, optional] stop_at_limits (default true), t_end_s
         (default S.t_burn_s)

Output:
  T - [struct] Histories (vectors over time), limit times, and a summary
---------------------------------------------------------------------------
%}
if nargin < 5, opts = struct(); end
if ~isfield(opts, 'stop_at_limits'), opts.stop_at_limits = true; end
if ~isfield(opts, 't_end_s'),        opts.t_end_s = S.t_burn_s;  end

%% 1. Time grid: end exactly at t_end with a step no larger than requested
n_steps = max(1, ceil(opts.t_end_s / P.dt_thermal_s));
dt_s = opts.t_end_s / n_steps;

%% 2. Bottle starting state (filled, settled at fill temperature)
V_b_m3 = S.bottle.v_internal_m3;
[rho_b, h_b_fill, u_b] = n2FromPT(P.p_storage_pressurant_pa, P.pressurant_fill_temp_k, G);
m_b_kg = rho_b * V_b_m3;
U_b_J  = m_b_kg * u_b;
if strcmpi(P.prepress_source, 'bottle')
    % Pre-press gas leaves the bottle at the bottle's enthalpy before ignition
    % (quick adiabatic blowdown; the hold before ignition is not modeled).
    m_pp_kg = S.n2.m_prepress_kg;
    U_b_J  = U_b_J - m_pp_kg * h_b_fill;
    m_b_kg = m_b_kg - m_pp_kg;
end
T_wall_b_K   = P.pressurant_fill_temp_k;
m_wall_b_kg  = P.cots_tank_wall_mass_kg;
A_wall_b_m2  = P.cots_tank_internal_area_m2;
m_b_start_kg = m_b_kg;

%% 3. Propellant-tank starting states
tanks(1) = initTank('LOX', S.ox, S.v_ox_m3, S.m_dot_ox_kgs, P.ox_density_kgm3, P.ox_temp_k, ...
    P.h_ullage_wall_ox_wm2k, P.h_ullage_surface_ox_wm2k, P.lox_gas_dissolution_fraction, ...
    P.p_tank_required_ox_pa, P.T_ullage_start_ox_k, P.T_wall_ullage_start_ox_k, S, P, G);
tanks(2) = initTank('Jet-A', S.fuel, S.v_fuel_m3, S.m_dot_fuel_kgs, P.fuel_density_kgm3, P.fuel_temp_k, ...
    P.h_ullage_wall_fuel_wm2k, P.h_ullage_surface_fuel_wm2k, 0, ...
    P.p_tank_required_fuel_pa, P.T_ullage_start_fuel_k, P.T_wall_ullage_start_fuel_k, S, P, G);

%% 4. Energy ledger (checks the bookkeeping; see summary.energy_error_frac)
E_start_J = U_b_J + sum(arrayfun(@(tk) tk.m_gas_kg*tk.h_gas_jkg - tk.p_gas_pa*tk.v_gas_m3, tanks));
E_in_J    = 0;   % Heat from walls and liquid, minus work on the liquid, minus dissolved gas enthalpy

%% 5. History arrays (index 1 = t = 0)
n = n_steps + 1;
H.t_s = (0:n_steps) * dt_s;
H.p_bottle_pa = NaN(1,n);  H.T_bottle_K = NaN(1,n);  H.T_bottle_wall_K = NaN(1,n);  H.m_bottle_kg = NaN(1,n);
H.p_reg_out_pa = NaN(1,n); H.p_reg_set_pa = NaN(1,n); H.droop = NaN(1,n); H.T_reg_out_K = NaN(1,n);
H.q_scfm = NaN(1,n);       H.q_max10_scfm = NaN(1,n);
H.p_tank_pa = NaN(2,n);    H.T_ullage_K = NaN(2,n);  H.m_ullage_kg = NaN(2,n);  H.v_ullage_m3 = NaN(2,n);
H.T_wall_mean_K = NaN(2,n);   % Mean temperature of the uncovered wall bands
H.mdot_in_kgs = NaN(2,n);     % Gas delivered to each ullage (excluding dissolved gas)
H.Q_wall_W = NaN(2,n);  H.Q_surface_W = NaN(2,n);

% Store the starting state
[T_b_K, p_b_pa] = n2FromRhoU(m_b_kg / V_b_m3, U_b_J / m_b_kg, G);
H.p_bottle_pa(1) = p_b_pa; H.T_bottle_K(1) = T_b_K; H.T_bottle_wall_K(1) = T_wall_b_K; H.m_bottle_kg(1) = m_b_kg;
for j = 1:2
    H.p_tank_pa(j,1) = tanks(j).p_gas_pa;   H.T_ullage_K(j,1) = tanks(j).T_gas_K;
    H.m_ullage_kg(j,1) = tanks(j).m_gas_kg; H.v_ullage_m3(j,1) = tanks(j).v_gas_m3;
    H.T_wall_mean_K(j,1) = exposedWallMean(tanks(j));
end

limits = struct('droop_s', NaN, 'bottle_s', NaN, 'lox_pressure_s', NaN, 'fuel_pressure_s', NaN);
dm_supplied_total = [0 0];  dm_reference_total = [0 0];
ok = true;  reason = '';  i_last = 1;

%% 6. Time loop
for i = 1:n_steps
    % --- 6.1 Bottle state ---
    rho_b = m_b_kg / V_b_m3;
    u_b   = U_b_J / m_b_kg;
    [T_b_K, p_b_pa] = n2FromRhoU(rho_b, u_b, G);
    h_b = u_b + p_b_pa / rho_b;                       % [J/kg] Enthalpy of gas leaving the bottle

    % --- 6.2-6.4 Regulator and both ullages, solved together ---
    [reg, tanks_new, step] = coupledRegulatorStep(tanks, p_b_pa, h_b, dt_s, P, C, G);
    if ~reg.can_flow
        % The bottle cannot drive any more gas: this ends both modes.
        limits.bottle_s = firstTime(limits.bottle_s, H.t_s(i));
        ok = false;  reason = 'Bottle pressure fell to the regulator outlet pressure';
        break
    end
    tanks = tanks_new;
    [T_out_K, ~] = n2FromPH(reg.p_out_pa, h_b, G);   % Isenthalpic throttling: outlet temperature

    dm_out_kg = 0;
    for j = 1:2
        dm_out_kg = dm_out_kg + step{j}.dm_supplied_kg;
        dm_supplied_total(j)  = dm_supplied_total(j)  + step{j}.dm_supplied_kg;
        dm_reference_total(j) = dm_reference_total(j) + step{j}.dm_reference_kg;
        E_in_J = E_in_J + step{j}.Q_wall_J + step{j}.Q_surface_J - step{j}.work_J ...
                 - (step{j}.dm_supplied_kg - step{j}.dm_in_kg) * h_b;   % Dissolved gas leaves with h_b
    end

    % --- 6.5 Bottle update ---
    if dm_out_kg >= m_b_kg
        ok = false;  reason = 'Bottle empty';  break
    end
    Q_b_J = P.h_wall_pressurant_wm2k * A_wall_b_m2 * (T_wall_b_K - T_b_K) * dt_s;  % [J] Wall -> gas
    U_b_J = U_b_J - dm_out_kg * h_b + Q_b_J;
    m_b_kg = m_b_kg - dm_out_kg;
    T_wall_b_K = T_wall_b_K - Q_b_J / (m_wall_b_kg * P.c_wall_pressurant_jkgk);
    E_in_J = E_in_J + Q_b_J;

    % --- Store histories (end of step i is index i+1) ---
    k = i + 1;
    [T_b_end_K, p_b_end_pa] = n2FromRhoU(m_b_kg / V_b_m3, U_b_J / m_b_kg, G);
    H.p_bottle_pa(k) = p_b_end_pa;  H.T_bottle_K(k) = T_b_end_K;
    H.T_bottle_wall_K(k) = T_wall_b_K;  H.m_bottle_kg(k) = m_b_kg;
    H.p_reg_out_pa(k) = reg.p_out_pa;  H.p_reg_set_pa(k) = reg.p_set_pa;  H.droop(k) = reg.droop;
    H.T_reg_out_K(k) = T_out_K;  H.q_scfm(k) = reg.q_scfm;  H.q_max10_scfm(k) = reg.q_max10_scfm;
    for j = 1:2
        H.p_tank_pa(j,k) = tanks(j).p_gas_pa;   H.T_ullage_K(j,k) = tanks(j).T_gas_K;
        H.m_ullage_kg(j,k) = tanks(j).m_gas_kg; H.v_ullage_m3(j,k) = tanks(j).v_gas_m3;
        H.T_wall_mean_K(j,k) = exposedWallMean(tanks(j));
        H.mdot_in_kgs(j,k) = step{j}.dm_in_kg / dt_s;
        H.Q_wall_W(j,k) = step{j}.Q_wall_J / dt_s;  H.Q_surface_W(j,k) = step{j}.Q_surface_J / dt_s;
    end
    i_last = k;

    % --- 6.6 Limits ---
    % The crossing time is interpolated linearly inside the step, so the
    % reported limit time is not rounded to the timestep.
    t_prev = H.t_s(k-1);  t_now = H.t_s(k);
    if strcmpi(P.regulator_model, 'chart') && reg.droop > P.regulator.droop_limit && isnan(limits.droop_s)
        limits.droop_s = crossingTime(t_prev, t_now, H.droop(k-1), reg.droop, P.regulator.droop_limit);
    end
    if tanks(1).p_gas_pa < tanks(1).p_required_pa && isnan(limits.lox_pressure_s)
        limits.lox_pressure_s = crossingTime(t_prev, t_now, H.p_tank_pa(1,k-1), tanks(1).p_gas_pa, tanks(1).p_required_pa);
    end
    if tanks(2).p_gas_pa < tanks(2).p_required_pa && isnan(limits.fuel_pressure_s)
        limits.fuel_pressure_s = crossingTime(t_prev, t_now, H.p_tank_pa(2,k-1), tanks(2).p_gas_pa, tanks(2).p_required_pa);
    end
    if opts.stop_at_limits
        if ~isnan(limits.droop_s)
            ok = false;  reason = sprintf('Regulator droop above %.0f%%', 100*P.regulator.droop_limit);  break
        elseif ~isnan(limits.lox_pressure_s)
            ok = false;  reason = 'LOX tank below its required pressure';  break
        elseif ~isnan(limits.fuel_pressure_s)
            ok = false;  reason = 'Jet-A tank below its required pressure';  break
        end
    end
end

%% 7. Trim histories to the simulated part
names = fieldnames(H);
for f = 1:numel(names)
    H.(names{f}) = H.(names{f})(:, 1:i_last);
end

%% 8. Summary
T = H;
T.dt_s = dt_s;
T.ok = ok;
T.reason = reason;
T.limits = limits;
limit_times = [limits.droop_s, limits.bottle_s, limits.lox_pressure_s, limits.fuel_pressure_s];
T.t_first_limit_s = min([limit_times, Inf]);   % Inf if no limit was reached
T.t_end_reached_s = H.t_s(end);
T.tank_names = {tanks.name};
T.p_required_pa = [tanks.p_required_pa];

E_end_J = U_b_J + sum(arrayfun(@(tk) tk.m_gas_kg*tk.h_gas_jkg - tk.p_gas_pa*tk.v_gas_m3, tanks));
sm.m_bottle_start_kg = m_b_start_kg;
sm.m_bottle_end_kg   = m_b_kg;
sm.m_used_kg         = m_b_start_kg - m_b_kg;
sm.p_bottle_end_pa   = H.p_bottle_pa(end);
sm.T_bottle_end_K    = H.T_bottle_K(end);
sm.T_reg_out_min_K   = min(H.T_reg_out_K);
sm.collapse_factor   = dm_supplied_total ./ max(dm_reference_total, eps);   % [LOX, Jet-A]
sm.m_supplied_kg     = dm_supplied_total;                                    % [LOX, Jet-A]
sm.droop_max         = max(H.droop);
sm.energy_error_frac = abs((E_end_J - E_start_J) - E_in_J) / max(abs(E_start_J), 1);
sm.mass_error_kg     = abs(sm.m_used_kg - sum(dm_supplied_total));
T.summary = sm;
T.tanks_end = tanks;   % Final tank states (wall band temperatures, etc.)
end

% =========================================================================
% Local helpers
% =========================================================================
function [reg, tanks, step] = coupledRegulatorStep(tanks, p_b_pa, h_b, dt_s, P, C, G)
% Finds the regulator outlet pressure that is consistent with the flow the
% two ullages draw at that pressure, then returns the stepped tanks.
%
%   residual(p_out) = p_out - p_reg(q(p_out))
%
% q(p_out) is the total gas taken from the bottle when both ullages are
% held at p_out - dp_check for this step (ullageStep; MATLAB passes
% structs by value, so trying a pressure does not change the real tanks).
% At p_out = p_set the residual is >= 0 (p_reg can only droop below the
% setting); at a pressure low enough that neither tank needs gas it is < 0
% (p_reg = p_set there). findRootBracketed finds the root in between.

% Heat and liquid outflow depend only on the start-of-step state: once per tank.
heat = cell(1,2);
for j = 1:2
    [tanks(j), heat{j}] = ullageHeatStep(tanks(j), dt_s);
end

reg0 = regulatorOutlet(p_b_pa, 0, P, C);          % Setting at zero flow
p_set_pa = reg0.p_set_pa;
if strcmpi(P.regulator_model, 'ideal') || ~reg0.can_flow
    % Perfect regulator (outlet fixed), or the bottle can no longer flow.
    [tanks, step, q_kgs] = inflowBothTanks(tanks, heat, min(p_set_pa, p_b_pa), h_b, dt_s, G, P);
    reg = regulatorOutlet(p_b_pa, q_kgs, P, C);
    return
end
residual = @(p_out_pa) p_out_pa - regulatorOutlet(p_b_pa, ...
                         totalDraw(tanks, heat, p_out_pa, h_b, dt_s, G, P), P, C).p_out_pa;
r_high = residual(p_set_pa);
if r_high <= 0
    p_out_pa = p_set_pa;                 % No droop: the tanks need no gas this step
else
    % Bracket the root. The outlet pressure changes slowly, so first try a
    % narrow bracket just below the setting / last outlet pressure, then
    % widen downward until the residual changes sign.
    p_guess_pa = min(p_set_pa, max([tanks.p_gas_pa]) + P.dp_check_valve_pa);
    p_low_pa = p_guess_pa - 2 * 6894.757;            % 2 psi below the guess
    r_low = residual(p_low_pa);
    p_top_pa = p_set_pa;  r_top = r_high;
    while r_low >= 0
        p_top_pa = p_low_pa;  r_top = r_low;         % Root is lower still
        p_low_pa = p_low_pa - 0.05 * p_set_pa;       % Step down 5% of the setting
        r_low = residual(p_low_pa);
    end
    p_out_pa = findRootBracketed(residual, p_low_pa, p_top_pa, r_low, r_top, 1);   % 1 Pa resolution
end
[tanks, step, q_kgs] = inflowBothTanks(tanks, heat, p_out_pa, h_b, dt_s, G, P);
reg = regulatorOutlet(p_b_pa, q_kgs, P, C);
reg.p_out_pa = p_out_pa;                 % The consistent outlet pressure
end

function q_kgs = totalDraw(tanks, heat, p_out_pa, h_b, dt_s, G, P)
% Total flow out of the bottle [kg/s] if the ullages were held at p_out - dp.
[~, ~, q_kgs] = inflowBothTanks(tanks, heat, p_out_pa, h_b, dt_s, G, P);
end

function [tanks, step, q_kgs] = inflowBothTanks(tanks, heat, p_out_pa, h_b, dt_s, G, P)
% Solves both ullages' inflow at the same regulator outlet pressure.
step = cell(1,2);
dm_kg = 0;
for j = 1:2
    [tanks(j), step{j}] = ullageStep(tanks(j), heat{j}, p_out_pa - P.dp_check_valve_pa, h_b, G);
    dm_kg = dm_kg + step{j}.dm_supplied_kg;
end
q_kgs = dm_kg / dt_s;
end

function tk = initTank(name, geom, v_liquid_m3, mdot_kgs, rho_liquid, T_liquid_K, ...
                       h_wall, h_surface, dissolution, p_required_pa, T_gas0_K, T_wall0_K, S, P, G)
% Starting state of one propellant tank: liquid volume, wall bands, and
% pre-pressed ullage gas at the lock-up pressure.
tk.name             = name;
tk.p_required_pa    = p_required_pa;
tk.area_surface_m2  = geom.area_inner_m2;
tk.rho_liquid_kgm3  = rho_liquid;
tk.mdot_liquid_kgs  = mdot_kgs;
tk.T_liquid_K       = T_liquid_K;
tk.h_wall_wm2k      = h_wall;
tk.h_surface_wm2k   = h_surface;
tk.dissolution_fraction = dissolution;
tk.include_wall     = P.include_tank_wall_heat;

tk.v_liquid_m3      = v_liquid_m3;                                  % [m^3] Loaded liquid
tk.v_liquid_end_m3  = v_liquid_m3 * P.residual_fraction;            % [m^3] Left at burnout
tk.v_gas_m3         = geom.v_total_m3 - v_liquid_m3;                % [m^3] Initial ullage

% Wall bands over the equivalent cylinder (same volume and inner diameter)
n_b = P.n_wall_bands;
dz_m = geom.l_equivalent_m / n_b;
tk.band_dz_m    = dz_m;                                             % [m] Height of one band
tk.band_z_m     = ((1:n_b) - 0.5) * dz_m;                           % [m] Band centres from the bottom
tk.band_area_m2 = pi * geom.d_inner_m * dz_m;                       % [m^2] Wetted area of one band
tk.band_mass_kg = geom.rho_wall_kgm3 * pi * (geom.d_inner_m + geom.t_wall_m) * geom.t_wall_m * dz_m; % [kg]
level0_m = v_liquid_m3 / geom.area_inner_m2;
tk.T_band_K = T_wall0_K * ones(1, n_b);                             % Uncovered bands: ullage wall temperature
tk.T_band_K(tk.band_z_m <= level0_m) = T_liquid_K;                  % Wetted bands: liquid temperature

% Pre-pressed gas at lock-up pressure and the chosen starting temperature
[rho0, h0] = n2FromPT(P.p_regulator_lockup_pa, T_gas0_K, G);
tk.p_gas_pa  = P.p_regulator_lockup_pa;
tk.T_gas_K   = T_gas0_K;
tk.h_gas_jkg = h0;
tk.m_gas_kg  = rho0 * tk.v_gas_m3;
tk.dm_last_kg = 0;                                                  % [kg] Inflow on the previous step (solver start)
end

function T_mean_K = exposedWallMean(tk)
% Mean temperature of the wall bands at least partly above the liquid (NaN if none).
level_m = tk.v_liquid_m3 / tk.area_surface_m2;
exposed = tk.band_z_m + tk.band_dz_m/2 > level_m;   % Bands at least partly uncovered
if any(exposed)
    T_mean_K = mean(tk.T_band_K(exposed));
else
    T_mean_K = NaN;
end
end

function t_first = firstTime(t_first, t_now)
% Keep the first time a limit was crossed.
if isnan(t_first), t_first = t_now; end
end

function t_cross = crossingTime(t_prev, t_now, y_prev, y_now, y_limit)
% Time at which y crossed y_limit, by linear interpolation inside the step.
% Falls back to the end of the step if the previous value is unknown.
if isnan(y_prev) || y_now == y_prev
    t_cross = t_now;
else
    frac = (y_limit - y_prev) / (y_now - y_prev);
    t_cross = t_prev + min(max(frac, 0), 1) * (t_now - t_prev);
end
end
