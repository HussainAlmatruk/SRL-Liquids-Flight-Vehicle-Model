function P = deriveEnginePerformance(P, C)
%{
---------------------------------------------------------------------------
deriveEnginePerformance
  Converts the CEA inputs into the engine values the model needs: throat
  and exit area, liftoff thrust and specific impulse. No tanks or burn
  duration are involved.

  Equations:
    Throat area from the definition of c*:   A_t = mdot * c* / p_c
    Exit area from the nozzle diameter:       A_e = pi * d_e^2 / 4
    Vacuum thrust (CEA Ivac already includes the exit-pressure term):
                                              F_vac = mdot * c_eff,vac
    Thrust at ambient pressure p_a:           F = eta * (F_vac - p_a * A_e)
    Specific impulse:                         Isp = F / (mdot * g0)
  where eta is the provisional net-thrust allowance (P.thrust_efficiency_ratio).
  Liftoff values use the launch-site ambient pressure.

  Consistency checks (stop the run rather than silently reuse stale CEA):
    - The CEA source conditions must match the chamber pressure, O/F and the
      expansion ratio implied by A_e/A_t (only if P.enforce_cea_match).
    - CEA's exit velocity, exit pressure and Ivac must agree within 0.1%:
          F_vac = mdot * v_e + p_e * A_e

Input:  P - [struct] Inputs;   C - [struct] Constants
Output: P - [struct] Inputs plus a_nozzle_throat_m2, a_nozzle_exit_m2,
            nozzle_expansion_ratio, f_vac_ideal_n, f_launch_ideal_n,
            f_thrust_n (liftoff, with allowance), i_sp_s
---------------------------------------------------------------------------
%}
positive = {'m_dot_total_kgs','p_chamber_pa','d_nozzle_exit_m','c_star_ms', ...
            'c_eff_vac_ideal_ms','p_ambient_launch_pa'};
for k = 1:numel(positive)
    validateattributes(P.(positive{k}), {'numeric'}, {'scalar','real','finite','positive'}, '', positive{k});
end
validateattributes(P.thrust_efficiency_ratio, {'numeric'}, {'scalar','real','finite','>',0,'<=',1});

P.a_nozzle_throat_m2     = P.m_dot_total_kgs * P.c_star_ms / P.p_chamber_pa; % [m^2]
P.d_nozzle_throat_m      = sqrt(4 * P.a_nozzle_throat_m2 / pi);            % [m]
P.a_nozzle_exit_m2       = pi * P.d_nozzle_exit_m^2 / 4;                   % [m^2]
P.nozzle_expansion_ratio = P.a_nozzle_exit_m2 / P.a_nozzle_throat_m2;      % [unitless]

if P.enforce_cea_match && ...
        (abs(P.p_chamber_pa / P.cea_chamber_pressure_pa - 1) > 1e-6 || ...
         abs(P.o_f_ratio - P.cea_o_f_ratio) > 1e-6 || ...
         abs(P.nozzle_expansion_ratio / P.cea_expansion_ratio - 1) > 1e-3)
    error('FlightVehicle:StaleCEA', ...
        'Engine point changed. Rerun CEA and update the CEA inputs (or set enforce_cea_match = false).');
end

P.f_vac_ideal_n    = P.m_dot_total_kgs * P.c_eff_vac_ideal_ms;                        % [N]
P.f_launch_ideal_n = P.f_vac_ideal_n - P.p_ambient_launch_pa * P.a_nozzle_exit_m2;     % [N]
P.f_thrust_n       = P.thrust_efficiency_ratio * P.f_launch_ideal_n;                  % [N] Liftoff thrust
if P.f_thrust_n <= 0
    error('FlightVehicle:InvalidThrust', 'Liftoff thrust must be positive.');
end
P.i_sp_s = P.f_thrust_n / (P.m_dot_total_kgs * C.g_earth_ms2);                         % [s]

% CEA's rounded table entries should agree with each other.
f_check_n = P.m_dot_total_kgs * P.v_exit_ms + P.p_exit_pa * P.a_nozzle_exit_m2;
if P.enforce_cea_match && abs(P.f_vac_ideal_n - f_check_n) > 0.001 * P.f_vac_ideal_n
    error('FlightVehicle:InconsistentCEA', 'CEA exit velocity, pressure and Ivac disagree by more than 0.1%%.');
end
end
