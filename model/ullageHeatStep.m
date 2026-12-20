function [tk, heat] = ullageHeatStep(tk, dt_s)
%{
---------------------------------------------------------------------------
ullageHeatStep
  First half of one ullage timestep: the parts that depend only on the
  state at the START of the step. Called once per tank per step, before
  the regulator/inflow solve (ullageStep).

  1. Liquid outflow and new gas volume
        dV = mdot_liquid / rho_liquid * dt   (never below the residual)
        V2 = V1 + dV
  2. Heat into the gas from the liquid surface (explicit, start-of-step
     gas temperature):
        Q_s = h_s * A_surface * (T_liquid - T_gas) * dt
     Positive when the liquid is warmer than the gas (Jet-A heating cold
     gas), negative when it is colder (LOX cooling warm gas).
  3. Heat into the gas from each uncovered wall band i:
        q_i = h_w * A_band * (T_band,i - T_gas) * dt
     and the band's own temperature change:
        T_band,i = T_band,i - q_i / (m_band * c_al(T_band,i))
     The liquid level is taken in the equivalent cylinder
     (level = V_liquid / A_surface). A band the level is passing through
     counts with only its uncovered fraction of area:
        f_i = (z_top,i - level) / dz,  clipped to 0..1,   A = f_i * A_band
     so the heat changes smoothly as the level drops instead of in steps
     of one whole band. The band temperature is one lumped value for the
     whole band (its full mass). Bands still under the liquid stay at
     liquid temperature, so a newly uncovered band starts at LOX
     temperature.

  Why explicit (start-of-step temperatures): it keeps each step simple and
  is stable because the gas and wall heat capacities are large compared
  with h*A*dt at the timesteps used (0.02-0.1 s). The timestep test checks the result does not
  change when dt is halved.

Inputs:
  tk   - [struct] Tank state at the start of the step
  dt_s - [s] Timestep

Outputs:
  tk   - [struct] Tank state with liquid volume and wall bands updated
  heat - [struct] dV_m3, V1_m3, V2_m3, Q_wall_J, Q_surface_J (into the gas)
---------------------------------------------------------------------------
%}

%% 1. Liquid outflow and new gas volume
dV_m3 = tk.mdot_liquid_kgs / tk.rho_liquid_kgm3 * dt_s;          % [m^3]
dV_m3 = max(0, min(dV_m3, tk.v_liquid_m3 - tk.v_liquid_end_m3));  % Never drain below the residual
heat.dV_m3 = dV_m3;
heat.V1_m3 = tk.v_gas_m3;
heat.V2_m3 = tk.v_gas_m3 + dV_m3;
tk.v_liquid_m3 = tk.v_liquid_m3 - dV_m3;

T_gas_K = tk.T_gas_K;   % Start-of-step gas temperature

%% 2. Liquid surface
heat.Q_surface_J = tk.h_surface_wm2k * tk.area_surface_m2 * (tk.T_liquid_K - T_gas_K) * dt_s; % [J]

%% 3. Uncovered wall bands
heat.Q_wall_J = 0;
if tk.include_wall
    level_m = tk.v_liquid_m3 / tk.area_surface_m2;     % [m] Liquid height in the equivalent cylinder
    z_top_m = tk.band_z_m + tk.band_dz_m/2;            % [m] Top edge of each band
    frac_exposed = min(max((z_top_m - level_m) / tk.band_dz_m, 0), 1);  % Uncovered fraction of each band
    exposed = find(frac_exposed > 0);
    for k = exposed(:)'
        q_J = tk.h_wall_wm2k * frac_exposed(k) * tk.band_area_m2 * (tk.T_band_K(k) - T_gas_K) * dt_s; % [J] into gas
        c_band_jkgk = aluminumSpecificHeat(tk.T_band_K(k));
        tk.T_band_K(k) = tk.T_band_K(k) - q_J / (tk.band_mass_kg * c_band_jkgk);
        heat.Q_wall_J = heat.Q_wall_J + q_J;
    end
end
end
