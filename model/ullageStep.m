function [tk, out] = ullageStep(tk, heat, p_target_pa, h_in_jkg, G)
%{
---------------------------------------------------------------------------
ullageStep
  Advances ONE propellant-tank ullage (the gas space above the liquid) by
  one timestep. The same function is used for the LOX and Jet-A tanks.

  PHYSICAL PICTURE
    The ullage gas is a control volume whose boundary moves down with the
    liquid surface. During a step:
      - liquid leaves, so the gas volume grows by dV = mdot_liq/rho_liq*dt
      - nitrogen flows in from the regulator with specific enthalpy h_in
        (throttling keeps the bottle's enthalpy, so h_in = h_bottle)
      - the gas exchanges heat Q with the liquid surface and with the
        tank wall that has been uncovered (the wall bands)
      - the gas pushes the liquid out, doing work p*dV on it

  ENERGY BALANCE (first law for an open, moving-boundary control volume)
        U2 - U1 = dm*h_in - p_avg*dV + Q,   p_avg = (p1 + p2)/2
    Writing U = H - p*V turns this into an ENTHALPY form:
        H2 = H1 + dm*h_in + Q + V_avg*(p2 - p1),   V_avg = V1 + dV/2
    (algebra: p2*V2 - p1*V1 - p_avg*dV = (p2 - p1)*V_avg).
    When the regulator is feeding the tank, the end pressure is known
    (p2 = p_target), so the only unknown is the inflow dm.

  MASS / VOLUME CONDITION
    The gas must exactly fill the new volume at the target pressure:
        f(dm) = rho(p2, h2(dm)) * V2 - (m1 + dm) = 0,   h2 = H2/(m1 + dm)
    rho(p, h) comes from the real-gas table (n2FromPH). f falls as dm grows
    (more mass, and warmer incoming gas lowers the density), so there is
    one root. It is found with findRootBracketed (Illinois method) on a
    bracket around the previous step's inflow, widened until f changes sign.

  NO-INFLOW CASE
    If f(0) <= 0, the gas already present would be at or above the target
    pressure after this step (for example warm tank walls heating it). A
    regulator cannot pull gas back out, so dm = 0 and the pressure floats
    above the target. Then the end state is found from density and
    internal energy: rho = m1/V2, u2 = (U1 - p_avg*dV + Q)/m1, with p2
    from n2FromRhoU (a few fixed-point passes because p_avg contains p2).

  HEAT TRANSFER (explicit: uses the gas temperature at the START of the step)
    Computed in ullageHeatStep (see its header):
    Liquid surface:  Q_s = h_s * A_surface * (T_liquid - T_gas) * dt
    Each uncovered wall band i (uncovered area fraction f_i):
                     q_i = h_w * f_i * A_band * (T_band,i - T_gas) * dt
                     T_band,i decreases by q_i / (m_band * c_al(T_band,i))
    Bands stay at liquid temperature while wetted, so a freshly uncovered
    band is at LOX temperature and cools the gas strongly.

  GAS LOST INTO THE LIQUID (LOX only, P.lox_gas_dissolution_fraction)
    A fixed fraction f of the delivered gas is assumed to dissolve or
    condense into the liquid as it arrives, so the bottle must supply
    dm*(1 + f) for the ullage to receive dm. The lost gas is removed at
    the inlet enthalpy and takes no further part.

  HOW THE STEP IS SPLIT
    The heat and the liquid outflow depend only on the state at the START
    of the step, so they are computed once by ullageHeatStep. This
    function then finds the inflow for a given target pressure. The
    regulator solve calls it several times per step with different trial
    pressures; MATLAB passes structs by value, so trying a pressure never
    changes the caller's tank.

Inputs:
  tk          - [struct] Tank state AFTER ullageHeatStep (liquid and wall updated)
  heat        - [struct] From ullageHeatStep: dV_m3, V1_m3, V2_m3, Q_wall_J, Q_surface_J
  p_target_pa - [Pa abs] Pressure the regulator is holding this tank at
  h_in_jkg    - [J/kg]   Specific enthalpy of the incoming gas
  G           - [struct] Nitrogen property model

Outputs:
  tk  - [struct] Updated tank state
  out - [struct] Step results: dm_in_kg (into the ullage), dm_supplied_kg
        (taken from the bottle), Q_wall_J, Q_surface_J, work_J, dm_reference_kg
        (inflow if the gas stayed at inlet conditions; used for the collapse
        factor), inflow (logical)
---------------------------------------------------------------------------
%}

dV_m3 = heat.dV_m3;
V1_m3 = heat.V1_m3;
V2_m3 = heat.V2_m3;
Q_wall_J    = heat.Q_wall_J;
Q_surface_J = heat.Q_surface_J;
Q_J = Q_wall_J + Q_surface_J;                    % [J] Total heat into the gas this step

%% 3. Solve for the inflow that holds the target pressure
m1_kg = tk.m_gas_kg;
p1_pa = tk.p_gas_pa;
H1_J  = m1_kg * tk.h_gas_jkg;
U1_J  = H1_J - p1_pa * V1_m3;
V_avg_m3 = V1_m3 + dV_m3 / 2;
p2_pa = p_target_pa;

% End enthalpy and the volume-matching residual, as functions of the inflow dm.
H2_of  = @(dm) H1_J + dm * h_in_jkg + Q_J + V_avg_m3 * (p2_pa - p1_pa);
excess = @(dm) volumeResidual(dm, m1_kg, H2_of, p2_pa, V2_m3, G);

f0 = excess(0);
if f0 > 0
    % Gas must be added. Bracket the root. The inflow changes little from
    % one step to the next, so start from a narrow bracket around the last
    % step's inflow and widen it until it contains the root.
    dm_guess = max([tk.dm_last_kg, dV_m3 * n2DensityPH(p2_pa, h_in_jkg, G), 1e-9]);
    dm_low = 0.8 * dm_guess;   f_low = excess(dm_low);
    if f_low <= 0                                     % Root is below the guess: use [0, dm_low]
        dm_high = dm_low;  f_high = f_low;  dm_low = 0;  f_low = f0;
    else
        dm_high = 1.25 * dm_guess;  f_high = excess(dm_high);
        while f_high > 0                              % Root is above: widen upward
            dm_low = dm_high;  f_low = f_high;
            dm_high = 2 * dm_high;  f_high = excess(dm_high);
        end
    end
    dm_kg = findRootBracketed(excess, dm_low, dm_high, f_low, f_high, 1e-12 + 1e-9 * dm_high);
    m2_kg = m1_kg + dm_kg;
    h2_jkg = H2_of(dm_kg) / m2_kg;
    out.inflow = true;
else
    % No inflow: the gas is already at or above the target pressure.
    dm_kg = 0;
    m2_kg = m1_kg;
    rho2  = m2_kg / V2_m3;
    p2_pa = p1_pa;                                   % First guess for the average pressure
    for pass = 1:5
        u2_jkg = (U1_J - 0.5 * (p1_pa + p2_pa) * dV_m3 + Q_J) / m2_kg;
        [~, p2_pa] = n2FromRhoU(rho2, u2_jkg, G);
    end
    h2_jkg = u2_jkg + p2_pa / rho2;
    out.inflow = false;
end
[T2_K, ~] = n2FromPH(p2_pa, h2_jkg, G);

%% 4. Bookkeeping
out.dm_in_kg       = dm_kg;                                       % [kg] Into the ullage
out.dm_supplied_kg = dm_kg * (1 + tk.dissolution_fraction);       % [kg] Out of the bottle
out.Q_wall_J       = Q_wall_J;
out.Q_surface_J    = Q_surface_J;
out.work_J         = 0.5 * (p1_pa + p2_pa) * dV_m3;               % [J] Done on the liquid
out.dm_reference_kg = n2DensityPH(p2_pa, h_in_jkg, G) * dV_m3;     % [kg] If no heat/mass transfer
out.dV_m3          = dV_m3;

tk.m_gas_kg  = m2_kg;
tk.h_gas_jkg = h2_jkg;
tk.p_gas_pa  = p2_pa;
tk.T_gas_K   = T2_K;
tk.v_gas_m3  = V2_m3;
tk.dm_last_kg = dm_kg;
end

% =========================================================================
% Local helpers
% =========================================================================
function r = volumeResidual(dm, m1_kg, H2_of, p2_pa, V2_m3, G)
% Mass the gas would need to fill V2 at (p2, h2) minus the mass it has.
m2_kg = m1_kg + dm;
h2_jkg = H2_of(dm) / m2_kg;
r = n2DensityPH(p2_pa, h2_jkg, G) * V2_m3 - m2_kg;
end

function rho_kgm3 = n2DensityPH(p_pa, h_jkg, G)
% Density only. Same as the second output of n2FromPH, but skips the
% temperature lookup because the inflow solve needs density only.
if strcmp(G.model, 'ideal')
    rho_kgm3 = p_pa / (G.R_jkgk * h_jkg / G.cp_jkgk);
else
    rho_kgm3 = n2Interpolate(G.ph_log10p, G.ph_h_jkg, G.ph_rho_kgm3, log10(p_pa), h_jkg, 'rho from p,h');
end
end
