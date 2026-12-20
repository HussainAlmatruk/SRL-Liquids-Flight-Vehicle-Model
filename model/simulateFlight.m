function F = simulateFlight(S, P, C)
%{
---------------------------------------------------------------------------
simulateFlight
  One-dimensional vertical flight: powered ascent, coast to apogee, and
  descent with no parachute until the vehicle returns to launch altitude.
  Gives apogee, max dynamic pressure, max drag and launch-tower exit speed.

  EQUATION OF MOTION (upward positive)
     dh/dt = v
     dv/dt = ( F_thrust(h) + F_drag(h, v) ) / m(t)  -  g0

     Thrust at the local ambient pressure (same formula as the liftoff value
     in deriveEnginePerformance; zero after burnout):
        F_thrust = eta * ( F_vac - p_a(h) * A_e )
     Drag always opposes the velocity:
        F_drag = -0.5 * rho(h) * v*|v| * Cd(Mach) * A_ref,   A_ref = pi*D^2/4
     Mass falls linearly while burning; nitrogen and residuals stay onboard:
        m(t) = max( m_liftoff - mdot * min(t, t_burn),  m_burnout )

  NUMERICS
     Classical 4th-order Runge-Kutta with step P.dt_flight_s. The burnout
     time is inserted into the time grid so no step straddles the thrust
     cutoff. Atmosphere from isaAtmosphere (no toolbox). The launch site's
     altitude is found from its ambient pressure by inverting the ISA
     troposphere formula, so liftoff thrust here equals the value used for
     TWR in the sizing:
        h_launch = (T0 / L0) * (1 - (p_launch / p0)^(R*L0/g0))
     Cd(Mach) is interpolated in the RASAero table (0 deg angle of attack)
     and held at the end values outside the table.

  NOT MODELED (all lower the real apogee): wind, launch angle and weather-
  cocking, thrust ramp-up/tail-off, angle of attack, parachutes. The drag
  data is a placeholder for a different airframe (see placeholder list).

Inputs:  S - [struct] Sizing (masses, flows);  P, C - inputs, constants
Output:  F - [struct] Time histories and summary values (names with units)
---------------------------------------------------------------------------
%}
validateattributes(P.dt_flight_s,    {'numeric'}, {'scalar','real','finite','positive'}, '', 'dt_flight_s');
validateattributes(P.t_flight_max_s, {'numeric'}, {'scalar','real','finite','>',S.t_burn_s}, '', 't_flight_max_s');

%% 1. Launch altitude from launch-site pressure (ISA troposphere inverted)
T0_K = 288.15;  p0_pa = 101325;  L0_kpm = 0.0065;  R_air = 287.05287;
F.h_launch_asl_m = (T0_K / L0_kpm) * (1 - (P.p_ambient_launch_pa / p0_pa)^(R_air * L0_kpm / C.g_earth_ms2)); % [m]

%% 2. Time grid with the exact burnout time
t_s = unique([0:P.dt_flight_s:P.t_flight_max_s, S.t_burn_s]);
n = numel(t_s);
area_ref_m2 = pi * P.d_vehicle_outer_m^2 / 4;               % [m^2]
mass_at = @(t) max(S.m_final_kg, S.m_total_kg - S.m_dot_total_kgs * min(t, S.t_burn_s)); % [kg]

h_m = zeros(1,n);  v_ms = zeros(1,n);  a_ms2 = zeros(1,n);
thrust_n = zeros(1,n);  drag_n = zeros(1,n);  q_pa = zeros(1,n);  mach = zeros(1,n);
[a_ms2(1), thrust_n(1), drag_n(1), q_pa(1), mach(1)] = ...
    accel(0, 0, mass_at(0), true, F.h_launch_asl_m, area_ref_m2, P, C);

%% 3. RK4 integration
i_end = n;
for i = 2:n
    dt = t_s(i) - t_s(i-1);
    t0 = t_s(i-1);  h0 = h_m(i-1);  v0 = v_ms(i-1);
    powered = t0 < S.t_burn_s;           % Thrust for the whole step (burnout is a grid point)
    k1v = accel(h0,             v0,             mass_at(t0),        powered, F.h_launch_asl_m, area_ref_m2, P, C);  k1h = v0;
    k2v = accel(h0 + k1h*dt/2,  v0 + k1v*dt/2,  mass_at(t0 + dt/2), powered, F.h_launch_asl_m, area_ref_m2, P, C);  k2h = v0 + k1v*dt/2;
    k3v = accel(h0 + k2h*dt/2,  v0 + k2v*dt/2,  mass_at(t0 + dt/2), powered, F.h_launch_asl_m, area_ref_m2, P, C);  k3h = v0 + k2v*dt/2;
    k4v = accel(h0 + k3h*dt,    v0 + k3v*dt,    mass_at(t0 + dt),   powered, F.h_launch_asl_m, area_ref_m2, P, C);  k4h = v0 + k3v*dt;
    v_ms(i) = v0 + dt/6 * (k1v + 2*k2v + 2*k3v + k4v);
    h_m(i)  = h0 + dt/6 * (k1h + 2*k2h + 2*k3h + k4h);
    [a_ms2(i), thrust_n(i), drag_n(i), q_pa(i), mach(i)] = ...
        accel(h_m(i), v_ms(i), mass_at(t_s(i)), t_s(i) < S.t_burn_s, F.h_launch_asl_m, area_ref_m2, P, C);
    if h_m(i) < 0 && i > 2
        i_end = i;                       % Back at launch altitude
        break
    end
end

%% 4. Outputs
keep = 1:i_end;
F.t_s = t_s(keep);   F.altitude_m = h_m(keep);   F.velocity_ms = v_ms(keep);
F.acceleration_ms2 = a_ms2(keep);  F.thrust_n = thrust_n(keep);  F.drag_n = drag_n(keep);
F.dynamic_pressure_pa = q_pa(keep);  F.mach = mach(keep);  F.mass_kg = mass_at(F.t_s);
F.reached_ground = h_m(i_end) < 0;

[F.h_max_m, i_apogee] = max(F.altitude_m);
F.t_apogee_s   = F.t_s(i_apogee);
F.maxq_pa      = max(F.dynamic_pressure_pa);
F.f_drag_max_n = max(abs(F.drag_n));
F.mach_max     = max(F.mach);
F.v_burnout_ms = interp1(F.t_s, F.velocity_ms, S.t_burn_s);
F.a_max_ms2    = max(F.acceleration_ms2);

% Launch-tower exit: first time the altitude reaches the tower length
i_tower = find(F.altitude_m >= P.l_launch_tower_m, 1);
if isempty(i_tower) || i_tower == 1
    F.v_tower_exit_ms = NaN;  F.t_tower_exit_s = NaN;
else
    frac = (P.l_launch_tower_m - F.altitude_m(i_tower-1)) / (F.altitude_m(i_tower) - F.altitude_m(i_tower-1));
    F.t_tower_exit_s  = F.t_s(i_tower-1) + frac * (F.t_s(i_tower) - F.t_s(i_tower-1));
    F.v_tower_exit_ms = F.velocity_ms(i_tower-1) + frac * (F.velocity_ms(i_tower) - F.velocity_ms(i_tower-1));
end
end

% =========================================================================
function [a_ms2, f_thrust_n, f_drag_n, q_pa, mach] = accel(h_agl_m, v_ms, m_kg, powered, h_launch_asl_m, area_ref_m2, P, C)
% Acceleration and the forces behind it at one state.
[~, a_sound_ms, p_amb_pa, rho_kgm3] = isaAtmosphere(h_launch_asl_m + max(h_agl_m, 0));
mach = abs(v_ms) / a_sound_ms;
mach_lookup = min(max(mach, P.aero_mach(1)), P.aero_mach(end));   % Hold end values
cd = linearLookup(P.aero_mach, P.aero_cd, mach_lookup);
q_pa = 0.5 * rho_kgm3 * v_ms^2;
f_drag_n = -q_pa * cd * area_ref_m2 * sign(v_ms);
if powered
    f_thrust_n = P.thrust_efficiency_ratio * (P.f_vac_ideal_n - p_amb_pa * P.a_nozzle_exit_m2);
else
    f_thrust_n = 0;
end
a_ms2 = (f_thrust_n + f_drag_n) / m_kg - C.g_earth_ms2;
end

function y = linearLookup(x_table, y_table, x)
% Linear interpolation in a sorted table for one point (x inside the table).
% Same result as interp1(..., 'linear'), written out because it is called
% four times per RK4 step and interp1 has a large per-call overhead.
i = find(x_table <= x, 1, 'last');
if i >= numel(x_table)
    y = y_table(end);
else
    w = (x - x_table(i)) / (x_table(i+1) - x_table(i));
    y = y_table(i) + w * (y_table(i+1) - y_table(i));
end
end
