function [D, K] = uiInputDefinitions(P, C, edits)
%{
---------------------------------------------------------------------------
uiInputDefinitions
  The catalogue of inputs the UI can edit. It holds labels, display units
  and limits only; VALUES always come from Vehicles/<vehicle>.m through
  getInputs. Add a row here when you add an input to the vehicle file.

  D - numeric and text inputs, shown in the editable tables.
      Each row: field, group, label, display unit, SI per display unit,
      minimum, maximum, explanation.
      NaN is accepted only for the fields in NAN_ALLOWED below.
  K - model settings shown as switches (true/false) or dropdowns (choices).
      Each row: field, label, kind ('switch' or 'choice'), choices, explanation.
      For 'regulator_name' the choices are the files in Regulators/.

  Optional third input: a struct of edits to validate against the
  catalogue (used before every run and when loading a saved case).
---------------------------------------------------------------------------
%}
psi = C.PSI_TO_PA;  in = C.IN_TO_M;
rows = {
 % --- Burn and limits ---
 't_burn_max_s','Burn and limits','Burn search cap','s',1,eps,Inf,'Upper end of the burn search (not a physical limit).';
 'burn_time_tolerance_s','Burn and limits','Burn search resolution','s',1,1e-4,1,'The burn search stops when the answer is known to this resolution.';
 't_burn_s','Burn and limits','Burn duration','s',1,eps,Inf,'Shows the solved burn after a run. Turn off "Solve burn time" to type one.';
 'twr_minimum_ratio','Burn and limits','Minimum liftoff TWR','ratio',1,eps,Inf,'Thrust at the launch site / liftoff weight.';
 'l_stack_max_m','Burn and limits','Stack length limit','in',in,eps,Inf,'Applies to the sections listed in stack_sections_in_limit (all but the nose cone).';
 % --- Feed pressure budget ---
 'dp_injector_ox_pa','Feed pressure budget','LOX injector drop','psi',psi,0,Inf,'At design flow.';
 'dp_injector_fuel_pa','Feed pressure budget','Jet-A injector drop','psi',psi,0,Inf,'At design flow.';
 'injector_dp_uncertainty_factor','Feed pressure budget','Injector drop uncertainty factor','ratio',1,1,Inf,'(1/0.9)^2 = 1.235 covers a 10% low discharge coefficient.';
 'dp_feed_ox_pa','Feed pressure budget','LOX feed losses','psi',psi,0,Inf,'Lines, valves, fittings between tank and injector.';
 'dp_feed_fuel_pa','Feed pressure budget','Jet-A feed losses','psi',psi,0,Inf,'Lines, valves, fittings between tank and injector.';
 'dp_tank_margin_pa','Feed pressure budget','Tank pressure margin','psi',psi,0,Inf,'Allowance for line-model and sensor error.';
 'p_meop_gauge_pa','Feed pressure budget','Shared tank MEOP','psia',psi,eps,Inf,'Maximum expected operating pressure used for both tanks. Each feed branch has its own required pressure.';
 % --- Regulator ---
 'p_regulator_lockup_gauge_pa','Regulator','Lock-up (zero-flow) setting','psia',psi,eps,Inf,'Droop is measured from this setting.';
 'dp_check_valve_pa','Regulator','Check-valve drop','psi',psi,0,Inf,'Between the regulator and each tank.';
 'p_regulator_margin_pa','Regulator','Ideal-regulator bottle margin','psi',psi,0,Inf,'Ideal regulator only: bottle must stay this far above the outlet.';
 % --- Propellants ---
 'ox_density_kgm3','Propellants','LOX density','kg/m^3',1,eps,Inf,'Liquid density for volume sizing.';
 'fuel_density_kgm3','Propellants','Jet-A density','kg/m^3',1,eps,Inf,'Liquid density for volume sizing.';
 'ox_temp_k','Propellants','Liquid oxygen temperature','K',1,eps,Inf,'Liquid surface and wetted-wall temperature.';
 'fuel_temp_k','Propellants','Jet-A temperature','K',1,eps,Inf,'Liquid surface and wetted-wall temperature.';
 'residual_fraction','Propellants','Residual propellant fraction','fraction',1,0,1-eps,'Fraction left in the tanks at burnout.';
 'ullage_fraction_ox','Propellants','LOX initial ullage','fraction',1,eps,1-eps,'Gas fraction of the LOX tank volume at ignition.';
 'ullage_fraction_fuel','Propellants','Jet-A initial ullage','fraction',1,eps,1-eps,'Gas fraction of the Jet-A tank volume at ignition.';
 % --- Nitrogen ---
 'p_storage_gauge_pa','Nitrogen','Bottle fill pressure','psia',psi,eps,Inf,'Absolute pressure at the fill site.';
 'pressurant_fill_temp_k','Nitrogen','Bottle fill temperature','K',1,eps,Inf,'Gas and wall start at this temperature.';
 'p_fill_ambient_pa','Nitrogen','Fill-site ambient pressure','psia',psi,eps,Inf,'Turns the fill gauge pressure into absolute.';
 'pressurant_molar_mass_kgmol','Nitrogen','Nitrogen molar mass','kg/mol',1,eps,Inf,'Ideal-gas model and SCFM conversion.';
 'cp_n2_jkgk','Nitrogen','Nitrogen cp (ideal model only)','J/(kg K)',1,eps,Inf,'Used only when the gas model is ideal.';
 'standard_temperature_k','Nitrogen','Standard-flow temperature','K',1,eps,Inf,'Defines SCFM.';
 'standard_pressure_pa','Nitrogen','Standard-flow pressure','psia',psi,eps,Inf,'Defines SCFM.';
 % --- Pre-press start state ---
 'T_ullage_start_ox_k','Pre-press start state','N2 above LOX, start temperature','K',1,75,400,'Gas in the LOX tank at ignition (after pre-press and hold).';
 'T_ullage_start_fuel_k','Pre-press start state','Jet-A ullage gas start temperature','K',1,75,400,'Gas in the Jet-A tank at ignition.';
 'T_wall_ullage_start_ox_k','Pre-press start state','LOX tank wall above liquid, start','K',1,75,400,'Uncovered LOX tank wall at ignition.';
 'T_wall_ullage_start_fuel_k','Pre-press start state','Jet-A tank wall above liquid, start','K',1,75,400,'Uncovered Jet-A tank wall at ignition.';
 % --- Heat transfer ---
 'h_ullage_wall_ox_wm2k','Heat transfer','h, LOX ullage gas to wall','W/(m^2 K)',1,0,Inf,'Natural-convection estimate 125-420; nominal 150.';
 'h_ullage_surface_ox_wm2k','Heat transfer','h, LOX ullage gas to liquid','W/(m^2 K)',1,0,Inf,'Stratified gas over liquid; nominal 25.';
 'h_ullage_wall_fuel_wm2k','Heat transfer','h, Jet-A ullage gas to wall','W/(m^2 K)',1,0,Inf,'Natural-convection estimate 40-70; nominal 50.';
 'h_ullage_surface_fuel_wm2k','Heat transfer','h, Jet-A ullage gas to liquid','W/(m^2 K)',1,0,Inf,'Nominal 25.';
 'lox_gas_dissolution_fraction','Heat transfer','Nitrogen lost into LOX','fraction',1,0,1,'Extra gas the bottle must supply, as a fraction of what reaches the LOX ullage. Literature 5-10%.';
 'h_wall_pressurant_wm2k','Heat transfer','h, bottle wall to gas','W/(m^2 K)',1,0,Inf,'Inside the nitrogen bottle.';
 'c_wall_pressurant_jkgk','Heat transfer','Bottle wall specific heat','J/(kg K)',1,eps,Inf,'Lumped bottle wall.';
 'n_wall_bands','Heat transfer','Wall bands per tank','count',1,1,500,'Resolution of the tank-wall heat model (whole number).';
 % --- Nitrogen bottle ---
 'pressurant_tank_name','Nitrogen bottle','Bottle name','text',1,0,Inf,'Name only.';
 'cots_tank_mass_kg','Nitrogen bottle','Empty mass with valve','kg',1,eps,Inf,'Counts in the vehicle mass.';
 'cots_tank_volume_m3','Nitrogen bottle','Water volume','L',0.001,eps,Inf,'Internal volume.';
 'cots_tank_outer_diameter_m','Nitrogen bottle','Outer diameter','in',in,eps,Inf,'Must fit inside the vehicle.';
 'cots_tank_length_m','Nitrogen bottle','Length with valve','in',in,eps,Inf,'Stack length.';
 'cots_tank_wall_thickness_m','Nitrogen bottle','Wall thickness (estimate)','mm',C.MM_TO_M,eps,Inf,'For the heat-transfer area only.';
 'cots_tank_valve_mass_kg','Nitrogen bottle','Valve mass (estimate)','kg',1,0,Inf,'Subtracted from the empty mass to get the wall thermal mass.';
 % --- Geometry and stack ---
 'd_vehicle_outer_m','Geometry and stack','Vehicle outer diameter','in',in,eps,Inf,'Tank OD = vehicle OD (structural tanks).';
 'wall_thickness_m','Geometry and stack','Separate airframe wall','in',in,0,Inf,'Zero for structural tanks.';
 'inner_clearance_m','Geometry and stack','Tank radial clearance','in',in,0,Inf,'Zero for structural tanks.';
 'l_engine_m','Geometry and stack','Engine','in',in,0,Inf,'Stack section.';
 'gap_engine_lox_m','Geometry and stack','Engine bay','in',in,0,Inf,'Stack section.';
 'gap_lox_fuel_m','Geometry and stack','LOX-Jet-A gap','in',in,0,Inf,'Stack section.';
 'gap_fuel_pres_m','Geometry and stack','Jet-A-N2 gap','in',in,0,Inf,'Stack section.';
 'l_avionics_bay_m','Geometry and stack','Avionics bay','in',in,0,Inf,'Stack section.';
 'l_recovery_bay_m','Geometry and stack','Recovery bay','in',in,0,Inf,'Stack section.';
 'l_nose_cone_m','Geometry and stack','Nose cone','in',in,0,Inf,'Stack section (not counted in the length limit by default).';
 % --- Tank construction ---
 't_cyl_ox_prescribed_m','Tank construction','LOX tank wall','in',in,eps,Inf,'Used when "Use typed wall thickness" is on.';
 't_cyl_fuel_prescribed_m','Tank construction','Jet-A tank wall','in',in,eps,Inf,'Used when "Use typed wall thickness" is on.';
 'm_empty_ox_tank_override_kg','Tank construction','LOX tank mass override','kg',1,0,Inf,'NaN = calculate the domed-tank mass; a number = use it.';
 'm_empty_fuel_tank_override_kg','Tank construction','Jet-A tank mass override','kg',1,0,Inf,'NaN = calculate the domed-tank mass; a number = use it.';
 'material_density_ox_kgm3','Tank construction','LOX tank material density','kg/m^3',1,eps,Inf,'6061: 2700.';
 'material_density_fuel_kgm3','Tank construction','Jet-A tank material density','kg/m^3',1,eps,Inf,'6061: 2700.';
 'material_allowable_stress_ox_pa','Tank construction','LOX tank allowable stress','MPa',1e6,eps,Inf,'ASME formula only (typed wall off).';
 'material_allowable_stress_fuel_pa','Tank construction','Jet-A tank allowable stress','MPa',1e6,eps,Inf,'ASME formula only (typed wall off).';
 'safety_factor','Tank construction','Safety factor','ratio',1,1,Inf,'ASME formula only.';
 'joint_efficiency_ox_tank','Tank construction','LOX joint efficiency','ratio',1,eps,1,'ASME formula only.';
 'joint_efficiency_fuel_tank','Tank construction','Jet-A joint efficiency','ratio',1,eps,1,'ASME formula only.';
 'corrosion_allowance_m','Tank construction','Corrosion allowance','mm',C.MM_TO_M,0,Inf,'ASME formula only.';
 % --- Vehicle mass ---
 'm_misc_and_plumbing_kg','Vehicle mass','Everything except tanks, bottle, propellants, N2','kg',1,0,Inf,'Team mass workbook estimate.';
 'm_additional_dry_kg','Vehicle mass','Added dry mass','kg',1,0,Inf,'Extra hardware for mass studies; added once, carried to burnout.';
 % --- Engine ---
 'p_chamber_pa','Engine','Chamber pressure','psia',psi,eps,Inf,'Must match the CEA source (if CEA check is on).';
 'm_dot_total_kgs','Engine','Prescribed propellant flow','kg/s',1,eps,Inf,'Fixed demand in this model. Tank-pressure changes do not update engine flow.';
 'o_f_ratio','Engine','Mixture ratio O/F','kg/kg',1,eps,Inf,'Must match the CEA source (if CEA check is on).';
 'd_nozzle_exit_m','Engine','Nozzle exit diameter','mm',C.MM_TO_M,eps,Inf,'Internal exit diameter.';
 'c_star_ms','Engine','c*','m/s',1,eps,Inf,'CEA.';
 'v_exit_ms','Engine','Exit velocity','m/s',1,eps,Inf,'CEA (excludes pressure thrust).';
 'p_exit_pa','Engine','Exit pressure','psia',psi,eps,Inf,'CEA.';
 'c_eff_vac_ideal_ms','Engine','Vacuum effective velocity','m/s',1,eps,Inf,'CEA Ivac (includes pressure thrust).';
 'thrust_efficiency_ratio','Engine','Net-thrust allowance','ratio',1,eps,1,'Provisional.';
 'p_ambient_launch_pa','Engine','Launch-site ambient pressure','psia',psi,eps,Inf,'Liftoff thrust, TWR, launch altitude, gauge-to-absolute.';
 'cea_chamber_pressure_pa','Engine','CEA source chamber pressure','psia',psi,eps,Inf,'Condition of the CEA run.';
 'cea_o_f_ratio','Engine','CEA source O/F','kg/kg',1,eps,Inf,'Condition of the CEA run.';
 'cea_expansion_ratio','Engine','CEA source expansion ratio','ratio',1,eps,Inf,'Condition of the CEA run.';
 % --- Flight and numerics ---
 'l_launch_tower_m','Flight and numerics','Launch tower length','ft',C.FT_TO_M,0,Inf,'For the tower exit speed.';
 'aero_data_file','Flight and numerics','Aero data file','text',1,0,Inf,'RASAero CSV at the repository root.';
 'dt_flight_s','Flight and numerics','Flight timestep','s',1,1e-4,1,'RK4 step.';
 't_flight_max_s','Flight and numerics','Flight time limit','s',1,eps,Inf,'Must exceed the burn.';
 'dt_thermal_s','Flight and numerics','Pressurization timestep','s',1,1e-3,0.5,'0.05 s default; 0.02 s changes the burn by ~0.03 s.';
};
D = cell2struct(rows, {'field','group','label','unit','scale','minimum','maximum','note'}, 2);
D = D(arrayfun(@(d) isfield(P, d.field), D));

regulators = dir(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'Regulators', '*.m'));
regulator_names = regexprep({regulators.name}, '\.m$', '');
settings = {
 'solve_burn_time','Solve burn time','switch',{},'On: find the longest burn meeting every limit. Off: use the typed burn duration.';
 'run_past_limit_for_plots','What-if run (burn past limits)','switch',{},'Also simulate tanks sized for the search cap with the limits off.';
 'gas_model','Nitrogen properties','choice',{'real','ideal'},'real: NIST equation-of-state table. ideal: p = rho R T (comparison only).';
 'regulator_model','Regulator model','choice',{'chart','ideal'},'chart: droop from the flow chart. ideal: outlet stays at lock-up.';
 'regulator_name','Regulator data file','choice',regulator_names,'A file in Regulators/ (copy AE873D.m to add one).';
 'prepress_source','Pre-press gas from','choice',{'ground','bottle'},'ground: extra gas from the ground panel. bottle: taken from the flight bottle.';
 'include_tank_wall_heat','Tank wall heat','switch',{},'Heat exchange between the ullage gas and the uncovered tank wall.';
 'prescribe_t','Use typed wall thickness','switch',{},'Off: ASME hoop formula on MEOP.';
 'enforce_cea_match','Stop if CEA data is stale','switch',{},'Checks chamber pressure, O/F and expansion ratio against the CEA source.';
};
K = cell2struct(settings, {'field','label','kind','choices','note'}, 2);
K = K(arrayfun(@(k) isfield(P, k.field), K));

if nargin >= 3, validateEdits(edits, D, K, P); end
% Keep the former comparison switch valid in old cases and the programmatic API.
K(strcmp({K.field}, 'run_past_limit_for_plots')) = [];
end

% =========================================================================
function validateEdits(edits, D, K, defaults)
% Checks a struct of edits before a run or when loading a saved case.
NAN_ALLOWED = {'t_burn_s', 'm_empty_ox_tank_override_kg', 'm_empty_fuel_tank_override_kg'};
assert(isstruct(edits) && isscalar(edits), 'Case inputs must be a scalar struct.');
names = fieldnames(edits);
for i = 1:numel(names)
    name = names{i};  value = edits.(name);
    k = find(strcmp({K.field}, name), 1);
    if ~isempty(k)
        if strcmp(K(k).kind, 'switch')
            assert(isscalar(value) && (islogical(value) || isnumeric(value)) && ismember(value, [0 1]), ...
                   '%s must be true or false.', K(k).label);
        else
            assert(ischar(value) && ismember(value, K(k).choices), '%s must be one of: %s', ...
                   K(k).label, strjoin(K(k).choices, ', '));
        end
        continue
    end
    idx = find(strcmp({D.field}, name), 1);
    assert(~isempty(idx), 'Unknown or derived input: %s', name);
    d = D(idx);
    if ischar(defaults.(name))
        assert(ischar(value), '%s must be text.', d.label);
    elseif isnumeric(value) && isscalar(value) && isnan(value) && ismember(name, NAN_ALLOWED)
        continue
    else
        assert(isnumeric(value) && isscalar(value) && isreal(value) && isfinite(value) && ...
               value >= d.minimum && value <= d.maximum, ...
               '%s must be a number between %g and %g %s.', d.label, (d.minimum + uiPressureOffset(name, defaults))/d.scale, ...
               (d.maximum + uiPressureOffset(name, defaults))/d.scale, d.unit);
        if strcmp(name, 'n_wall_bands')
            assert(value == round(value), 'Wall bands must be a whole number.');
        end
    end
end
end
