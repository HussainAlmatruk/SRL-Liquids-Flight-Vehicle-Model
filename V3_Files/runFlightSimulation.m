function [h_max_m, f_drag_max_n, maxq_pa, altitude_m, velocity_ms, ...
        acceleration_ms2, t_s, end_of_flight_event, history] = runFlightSimulation( ...
        m_total_kg, m_final_kg, m_dot_total_kgs, d_vehicle_outer_m, P, C)
% runFlightSimulation - Calculate flight AFTER burn duration and mass sizing.
% Inputs are launch/final mass [kg], propellant flow [kg/s], vehicle diameter
% [m], vehicle inputs P, and constants C. Returns apogee [m], maximum drag [N],
% Max-Q [Pa], altitude/velocity/acceleration histories [m, m/s, m/s^2], time
% [s], and the index of the ground crossing (empty if not reached).
% Optional ninth output: Scorpion thrust, signed drag, dynamic pressure,
% Mach, and mass histories for the UI. Heritage returns an empty struct.
%
% Scorpion uses the main calculation below: RK4 advances altitude and
% velocity while mass decreases during the burn. The local acceleration
% function calculates drag and thrust at each stage's ambient pressure.
% There is no startup/shutdown, wind, tilt or nozzle-separation model.
% The unchanged Taipan integrator is a local function at the end of this file.

history = struct(); % Additional readout; the original eight outputs are unchanged.
% Select the current engine calculation or the unchanged heritage path.
% Scorpion continues through the main function below; Taipan returns early.
if ~isfield(P, 'c_eff_vac_ideal_ms')
    [h_max_m, f_drag_max_n, maxq_pa, altitude_m, velocity_ms, acceleration_ms2, t_s, end_of_flight_event] = ...
        runHeritageFlightSimulation(m_total_kg, m_final_kg, m_dot_total_kgs, d_vehicle_outer_m, P, C);
    return
end

validateattributes(P.dt_flight_s, {'numeric'}, {'scalar','real','finite','positive'});
validateattributes(P.t_flight_max_s, {'numeric'}, {'scalar','real','finite','>',P.t_burn_s});

% Match launch pressure to an ISA altitude, so the static TWR calculation
% and first flight step use the same ambient pressure. Flight altitude is
% then AGL (above launch); atmosisa receives altitude above sea level.
h_launch_asl_m = fzero(@(h_asl_m) isaPressure(h_asl_m) - P.p_ambient_reference_pa, [0, 11000]); % [m]
% Include the exact burnout time to avoid a step that straddles cutoff.
t_s = unique([0:P.dt_flight_s:P.t_flight_max_s, P.t_burn_s]); % [s]
altitude_m = zeros(size(t_s));      % [m AGL]
velocity_ms = zeros(size(t_s));     % [m/s] Upward positive
acceleration_ms2 = zeros(size(t_s));% [m/s^2]
f_drag_n = zeros(size(t_s));        % [N] Signed force, opposing velocity
q_pa = zeros(size(t_s));            % [Pa] Dynamic pressure at each state
thrust_n = zeros(size(t_s));        % [N] Net thrust at each recorded state
mach_ratio = zeros(size(t_s));      % [unitless] Speed / local sound speed
area_cross_m2 = pi * d_vehicle_outer_m^2 / 4; % [m^2]
end_of_flight_event = [];           % Empty if the integration horizon ends first
[acceleration_ms2(1), f_drag_n(1), q_pa(1), thrust_n(1), mach_ratio(1)] = acceleration( ...
    0, 0, m_total_kg, true, h_launch_asl_m, area_cross_m2, P, C);

for i = 2:numel(t_s)
    dt_s = t_s(i) - t_s(i-1); % [s] May be shorter at the exact burnout time
    h0_m = altitude_m(i-1);  % [m]
    v0_ms = velocity_ms(i-1); % [m/s]
    powered = t_s(i-1) < P.t_burn_s;
    % Propellant is removed only during powered flight; N2 stays onboard.
    m0_kg = max(m_final_kg, m_total_kg - m_dot_total_kgs * min(t_s(i-1), P.t_burn_s));
    m_mid_kg = max(m_final_kg, m_total_kg - m_dot_total_kgs * min(t_s(i-1)+dt_s/2, P.t_burn_s));
    m1_kg = max(m_final_kg, m_total_kg - m_dot_total_kgs * min(t_s(i), P.t_burn_s));

    % RK4 stages: recalculate ambient pressure, thrust and drag at each one.
    a1_ms2 = acceleration(h0_m, v0_ms, m0_kg, powered, h_launch_asl_m, area_cross_m2, P, C);
    v2_ms = v0_ms + a1_ms2 * dt_s/2;
    a2_ms2 = acceleration(h0_m + v0_ms*dt_s/2, v2_ms, m_mid_kg, powered, h_launch_asl_m, area_cross_m2, P, C);
    v3_ms = v0_ms + a2_ms2 * dt_s/2;
    a3_ms2 = acceleration(h0_m + v2_ms*dt_s/2, v3_ms, m_mid_kg, powered, h_launch_asl_m, area_cross_m2, P, C);
    v4_ms = v0_ms + a3_ms2 * dt_s;
    a4_ms2 = acceleration(h0_m + v3_ms*dt_s, v4_ms, m1_kg, powered, h_launch_asl_m, area_cross_m2, P, C);
    velocity_ms(i) = v0_ms + dt_s/6 * (a1_ms2 + 2*a2_ms2 + 2*a3_ms2 + a4_ms2);
    altitude_m(i) = h0_m + dt_s/6 * (v0_ms + 2*v2_ms + 2*v3_ms + v4_ms);
    [acceleration_ms2(i), f_drag_n(i), q_pa(i), thrust_n(i), mach_ratio(i)] = acceleration( ...
        altitude_m(i), velocity_ms(i), m1_kg, t_s(i) < P.t_burn_s, ...
        h_launch_asl_m, area_cross_m2, P, C);
    if altitude_m(i) < 0
        end_of_flight_event = i; % [index] Ground crossing, within one timestep
        break
    end
end

% Return only simulated samples. In particular, padded zeros must not
% masquerade as a ground event or corrupt spreadsheet time-series lengths.
t_s = t_s(1:i);
altitude_m = altitude_m(1:i);
velocity_ms = velocity_ms(1:i);
acceleration_ms2 = acceleration_ms2(1:i);
h_max_m = max(altitude_m);          % [m AGL]
f_drag_max_n = max(abs(f_drag_n(1:i))); % [N] Magnitude, independent of direction
maxq_pa = max(q_pa(1:i));           % [Pa] Maximum q, not max drag / final Cd
history.thrust_n = thrust_n(1:i);
history.drag_n = f_drag_n(1:i);
history.dynamic_pressure_pa = q_pa(1:i);
history.mach_ratio = mach_ratio(1:i);
history.mass_kg = max(m_final_kg, m_total_kg - m_dot_total_kgs*min(t_s, P.t_burn_s));
if isempty(end_of_flight_event)
    warning('FlightVehicle:FlightHorizon', 'Flight did not reach the ground before t_flight_max_s.');
end
end

function p_pa = isaPressure(h_asl_m)
% Small adapter for fzero: atmosisa's third output is absolute pressure.
[~, ~, p_pa] = atmosisa(h_asl_m);
end

function [a_ms2, f_drag_n, q_pa, f_thrust_n, mach_ratio] = acceleration(h_agl_m, v_ms, m_kg, powered, ...
        h_launch_asl_m, area_cross_m2, P, C)
% Drag uses speed (positive Mach) and always opposes signed velocity.
[~, a_sound_ms, p_ambient_pa, rho_kgm3] = atmosisa(h_launch_asl_m + max(0, h_agl_m));
mach_ratio = abs(v_ms) / a_sound_ms; % [unitless]
% Bound the placeholder lookup to its tabulated range; extrapolation can
% otherwise create nonphysical negative Cd. Replacement aero data is needed.
mach_lookup_ratio = min(max(mach_ratio, min(P.rasaero_data_0_AoA.Mach)), max(P.rasaero_data_0_AoA.Mach));
cd_ratio = interp1(P.rasaero_data_0_AoA.Mach, P.rasaero_data_0_AoA.CD, mach_lookup_ratio, 'linear');
q_pa = 0.5 * rho_kgm3 * v_ms^2; % [Pa]
f_drag_n = -q_pa * cd_ratio * area_cross_m2 * sign(v_ms); % [N]
f_thrust_n = 0; % [N] Coast
if powered
    % CEA vacuum thrust already includes exit-pressure thrust. Subtract the
    % ambient-pressure force, then apply the provisional net-thrust allowance.
    f_thrust_n = P.thrust_efficiency_ratio * ...
        (P.f_vac_ideal_n - p_ambient_pa * P.a_nozzle_exit_m2); % [N]
end
a_ms2 = (f_thrust_n + f_drag_n) / m_kg - C.g_earth_ms2; % [m/s^2]
end

% =========================================================================
% HERITAGE TAIPAN ONLY - retained equations for reproducing earlier studies.
% Current Scorpion work does not need changes below this line.
% =========================================================================
function [h_max_m, f_drag_max_n, maxq_pa, altitude_m, velocity_ms, acceleration_ms2, t_s, end_of_flight_event] = runHeritageFlightSimulation( ...
    m_total_kg, m_final_kg, m_dot_total_kgs, d_vehicle_outer_m, P, C)
%{
---------------------------------------------------------------------------
runFlightSimulation
  Runs a 1D time-stepping flight simulation using the ISA atmosphere model
  and RASAero drag data to estimate apogee and key aerodynamic loads.

Inputs:
  m_total_kg        - [kg]    Liftoff (wet) mass
  m_final_kg        - [kg]    Post-burnout (dry + residual) mass
  m_dot_total_kgs   - [kg/s]  Total propellant mass flow rate
  d_vehicle_outer_m - [m]     Vehicle outer diameter (for cross-sectional area)
  P  - [struct] Design inputs from getInputs()  (uses P.t_burn_s, P.f_thrust_n, P.rasaero_data_0_AoA)
  C  - [struct] Physical constants from getConstants()  (uses C.g_earth_ms2)

Outputs:
  h_max_m             - [m]      Estimated apogee altitude
  f_drag_max_n        - [N]      Maximum drag force experienced during flight
  maxq_pa             - [Pa]     Maximum dynamic pressure (Max-Q)
  altitude_m          - [m]      Altitude array over the simulation time
  velocity_ms         - [m/s]    Velocity array over the simulation time
  end_of_flight_event - [index]  Time index when the rocket returns to ground
---------------------------------------------------------------------------
%}

t_s                = 0:0.01:120;             % [s]     Time interval and step to analyze
altitude_m       = zeros(size(t_s));          % [m]     Pre-allocate altitude array
velocity_ms      = zeros(size(t_s));          % [m/s]   Pre-allocate velocity array
vehicle_mach     = zeros(size(t_s));          % [m/s]   Pre-allocate mach number array
acceleration_ms2 = zeros(size(t_s));          % [m/s^2] Pre-allocate acceleration array
f_drag_n         = zeros(size(t_s));          % [N]     Pre-allocate drag force array
thrust_n         = zeros(size(t_s)); thrust_n(t_s<=P.t_burn_s) = P.f_thrust_n; % [N] Make thrust array (should be zero after burnout)
m_total_sim_kg   = m_total_kg - m_dot_total_kgs .* t_s .* (thrust_n>0); m_total_sim_kg(t_s>P.t_burn_s) = m_final_kg; % [kg] Array of vehicle total mass over time
dt_s             = t_s(2) - t_s(1);            % [s]     time step
area_cross_m2    = pi * (d_vehicle_outer_m/2)^2; % [m^2] Vehicle cross-sectional area

% Step through time to calculate altitue, velocity, and acceleration using RK4
for n = 2:max(size(t_s))
    % Current state
    y0 = altitude_m(n-1);
    v0 = velocity_ms(n-1);
    
    % Mass and Thrust evaluated at current, mid, and next steps
    T_0   = thrust_n(n-1);
    m_0   = m_total_sim_kg(n-1);
    T_mid = (thrust_n(n-1) + thrust_n(n)) / 2;
    m_mid = (m_total_sim_kg(n-1) + m_total_sim_kg(n)) / 2;
    T_1   = thrust_n(n);
    m_1   = m_total_sim_kg(n);

    % --- Runge-Kutta 4th Order Steps ---
    % k1
    [a_k1, ~, ~, ~] = calc_accel(y0, v0, T_0, m_0, area_cross_m2, P, C);
    k1_y = v0;
    k1_v = a_k1;
    
    % k2
    [a_k2, ~, ~, ~] = calc_accel(y0 + k1_y * dt_s/2, v0 + k1_v * dt_s/2, T_mid, m_mid, area_cross_m2, P, C);
    k2_y = v0 + k1_v * dt_s/2;
    k2_v = a_k2;
    
    % k3
    [a_k3, ~, ~, ~] = calc_accel(y0 + k2_y * dt_s/2, v0 + k2_v * dt_s/2, T_mid, m_mid, area_cross_m2, P, C);
    k3_y = v0 + k2_v * dt_s/2;
    k3_v = a_k3;
    
    % k4
    [a_k4, ~, ~, ~] = calc_accel(y0 + k3_y * dt_s, v0 + k3_v * dt_s, T_1, m_1, area_cross_m2, P, C);
    k4_y = v0 + k3_v * dt_s;
    k4_v = a_k4;
    
    % --- Update State Arrays ---
    velocity_ms(n) = v0 + (dt_s / 6) * (k1_v + 2*k2_v + 2*k3_v + k4_v);
    altitude_m(n)  = y0 + (dt_s / 6) * (k1_y + 2*k2_y + 2*k3_y + k4_y);
    
    % --- Record properties for the newly updated state ---
    [acceleration_ms2(n), f_drag_n(n), vehicle_mach(n), C_D] = calc_accel(altitude_m(n), velocity_ms(n), T_1, m_1, area_cross_m2, P, C);
    
    % end the simulation if the rocket reaches the ground
    if altitude_m(n) < 0
        break
    end
end

h_max_m      = max(altitude_m);                     % [m]  Estimated apogee
f_drag_max_n = max(f_drag_n);                        % [N]  Maximum drag force
maxq_pa      = f_drag_max_n/(C_D * area_cross_m2);  % [Pa] Maximum dynamic pressure (derived from F_drag = q * C_D * A)

end_of_flight_event = find(altitude_m(10:end)==0,1,'first'); % [index] Find time index when flight ends (rocket hits ground). Starts search after 10 steps to avoid t=0.

end

% =========================================================================
% Local Helper Function
% =========================================================================
function [a, f_drag, mach, cd] = calc_accel(y, v, thrust, mass, area_cross, P, C)
    % Bound y to >= 0 to prevent atmosisa from crashing if an RK4 intermediate step dips slightly negative
    [~, v_mach1, ~, rho, ~, ~] = atmosisa(max(0, y)); 
    mach = v / v_mach1;
    cd = interp1(P.rasaero_data_0_AoA.Mach, P.rasaero_data_0_AoA.CD, mach, "linear", "extrap");
    f_drag = -0.5 * rho * cd * area_cross * v * abs(v);
    a = (thrust + f_drag) / mass - C.g_earth_ms2;
end
