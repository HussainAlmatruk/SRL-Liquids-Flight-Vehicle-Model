function T = tankGeometry(v_liquid_m3, ullage_fraction, t_prescribed_m, ...
                          rho_material_kgm3, allowable_pa, joint_efficiency, m_override_kg, P)
%{
---------------------------------------------------------------------------
tankGeometry
  Geometry and empty mass of one propellant tank, modeled as a cylinder
  with two 2:1 ellipsoidal heads (basic domed tank). The real tanks use a
  dome-and-flat-plate closure whose mass comes from the structures sheet;
  type that mass into the override input to use it here.

  Steps:
    1. Total internal volume. The liquid fills (1 - ullage fraction):
           V_tank = V_liquid / (1 - f_ullage)
    2. Wall thickness: the prescribed value, or (prescribe_t = false) the
       ASME thin-wall hoop formula on MEOP:
           t = p_MEOP*SF*D / (2*sigma_allow*E_joint) + corrosion allowance
    3. Heads: two 2:1 ellipsoidal heads hold (2/3)*pi*r_i^3 together and
       each is r_o/2 tall, so two heads add D/2 to the length.
    4. Cylinder length from the remaining volume:
           L_cyl = (V_tank - V_heads) / (pi * r_i^2)
    5. Empty mass = material density x shell volume (cylinder + heads), or
       the override value when it is a number.
    6. Wall-band geometry for the ullage heat model: the tank is treated as
       an EQUIVALENT CYLINDER of the same internal volume and diameter,
       height L_eq = V_tank / A_i. (Head shape is ignored for heat transfer.)

Output T fields: d_outer_m, d_inner_m, t_wall_m, v_total_m3, v_heads_m3,
  l_cyl_m, l_total_m, m_empty_kg, mass_source, area_inner_m2, l_equivalent_m
---------------------------------------------------------------------------
%}
T.d_outer_m = P.d_tank_outer_m;                      % [m] Structural tank: OD = vehicle OD
r_outer_m   = T.d_outer_m / 2;

% 1. Total internal volume
T.v_total_m3 = v_liquid_m3 / (1 - ullage_fraction);  % [m^3]

% 2. Wall thickness
if P.prescribe_t
    T.t_wall_m = t_prescribed_m;                                       % [m]
else
    T.t_wall_m = P.p_meop_pa * P.safety_factor * T.d_outer_m / ...
                 (2 * allowable_pa * joint_efficiency) + P.corrosion_allowance_m; % [m]
end
if T.t_wall_m <= 0 || T.t_wall_m >= r_outer_m
    error('FlightVehicle:TankGeometry', 'Tank wall thickness leaves no usable interior.');
end
r_inner_m   = r_outer_m - T.t_wall_m;
T.d_inner_m = 2 * r_inner_m;                         % [m]

% 3-4. Heads and cylinder
T.v_heads_m3 = (2/3) * pi * r_inner_m^3;             % [m^3] Both 2:1 ellipsoidal heads
T.l_cyl_m    = (T.v_total_m3 - T.v_heads_m3) / (pi * r_inner_m^2);   % [m]
if T.l_cyl_m < 0
    error('FlightVehicle:TankGeometry', 'Required volume is smaller than the two tank heads.');
end
T.l_total_m  = T.l_cyl_m + T.d_outer_m / 2;           % [m] Cylinder + two heads (each r_o/2 tall)

% 5. Empty mass
shell_cyl_m3   = pi * (r_outer_m^2 - r_inner_m^2) * T.l_cyl_m;    % [m^3]
shell_heads_m3 = (2/3) * pi * (r_outer_m^3 - r_inner_m^3);        % [m^3]
T.m_empty_calculated_kg = rho_material_kgm3 * (shell_cyl_m3 + shell_heads_m3); % [kg]
if isnan(m_override_kg)
    T.m_empty_kg  = T.m_empty_calculated_kg;
    T.mass_source = 'calculated (domed tank)';
else
    T.m_empty_kg  = m_override_kg;
    T.mass_source = 'override input';
end

% 6. Equivalent cylinder for the wall-band heat model
T.area_inner_m2  = pi * r_inner_m^2;                 % [m^2] Liquid surface area
T.l_equivalent_m = T.v_total_m3 / T.area_inner_m2;   % [m] Same volume, same inner diameter
T.rho_wall_kgm3  = rho_material_kgm3;                % [kg/m^3] For wall thermal mass
end
