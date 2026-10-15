function D = uiInputDefinitions(P, C, edits)
% uiInputDefinitions - The editable input catalogue, not a set of defaults.
% Values ALWAYS come from Vehicles/<vehicle>.m through getInputs.
% Each row: field, group, label, display unit, SI units per display unit,
% minimum, maximum, explanation. Add a row here when adding an input.
% NaN is allowed only for an unresolved automatic burn. Logical/text fields
% are identified from their existing MATLAB value, not from a second schema.
% Optional third argument validates a saved/session input struct against the
% same catalogue before either the UI or the runner accepts it.
rows = {
 'p_chamber_pa','Engine','Chamber pressure','psia',C.PSI_TO_PA,eps,Inf,'Requires matching CEA source data.';
 'm_dot_total_kgs','Engine','Total propellant flow','kg/s',1,eps,Inf,'LOX plus Jet-A mass flow; tied to the CEA geometry.';
 'o_f_ratio','Engine','Oxidizer / fuel mass ratio','kg/kg',1,eps,Inf,'Requires matching CEA mixture ratio.';
 'd_nozzle_exit_m','Engine','Nozzle exit diameter','mm',C.MM_TO_M,eps,Inf,'Internal exit diameter.';
 'c_star_ms','Engine','Characteristic velocity c*','m/s',1,eps,Inf,'Ideal CEA operating point.';
 'v_exit_ms','Engine','Physical exit velocity','m/s',1,eps,Inf,'Excludes pressure thrust.';
 'p_exit_pa','Engine','Exit pressure','kPa absolute',1000,eps,Inf,'Ideal CEA exit pressure.';
 'c_eff_vac_ideal_ms','Engine','Vacuum effective velocity','m/s',1,eps,Inf,'Includes exit pressure thrust.';
 'p_ambient_reference_pa','Engine','Ambient pressure','kPa absolute',1000,eps,Inf,'Sets launch atmosphere and thrust at launch.';
 'thrust_efficiency_ratio','Engine','Net-thrust allowance','ratio',1,eps,1,'Provisional allowance, not measured efficiency.';
 'cea_chamber_pressure_pa','CEA source','Source chamber pressure','psia',C.PSI_TO_PA,eps,Inf,'Enter only with a corresponding CEA solution.';
 'cea_o_f_ratio','CEA source','Source O/F ratio','kg/kg',1,eps,Inf,'CEA source condition, used for consistency checks.';
 'cea_expansion_ratio','CEA source','Source expansion ratio','ratio',1,eps,Inf,'CEA exit area / throat area.';
 'f_thrust_n','Engine','Thrust','N',1,eps,Inf,'Fixed thrust for the Taipan model.';
 'i_sp_s','Engine','Specific impulse','s',1,eps,Inf,'Fixed specific impulse for the Taipan model.';
 'solve_burn_time','Burn and limits','Solve longest feasible burn','true/false',1,0,1,'Automatic sizing requires the COTS and coupled thermal models.';
 't_burn_max_s','Burn and limits','Thermal duration cap','s',1,eps,Inf,'Imposed cap, not a temperature prediction.';
 'dt_burn_search_s','Numerical settings','Burn search step','s',1,eps,Inf,'Smaller steps take longer to search.';
 't_burn_s','Burn and limits','Burn duration','s',1,eps,Inf,'Shows the solved duration after a run. Turn off Solve longest feasible burn to enter a duration yourself.';
 'p_regulator_margin_pa','Burn and limits','Regulator headroom','psi differential',C.PSI_TO_PA,0,Inf,'Additional bottle pressure required above tank setpoints.';
 'l_airframe_max_m','Burn and limits','Maximum modeled stack length','in',C.IN_TO_M,eps,Inf,'Tanks, active gaps, and separate non-tank allowance.';
 'twr_minimum_ratio','Burn and limits','Minimum liftoff TWR','ratio',1,eps,Inf,'Thrust at launch / liftoff weight.';
 'l_non_tank_allowance_m','Burn and limits','Non-tank length allowance','in',C.IN_TO_M,0,Inf,'Separate active allowance. Future layout lengths are not automatically included.';
 'm_additional_dry_kg','Vehicle mass','Added vehicle mass','kg',1,0,Inf,'Extra dry mass above the miscellaneous/plumbing allowance. Added once and carried through burnout. Changes TWR and flight; automatic sizing may shorten the burn. Does not add bottle thermal mass.';
 'ox_density_kgm3','Propellants','LOX density','kg/m^3',1,eps,Inf,'Liquid density used for volume sizing.';
 'fuel_density_kgm3','Propellants','Jet-A density','kg/m^3',1,eps,Inf,'Liquid density used for volume sizing.';
 'pressurant_molar_mass_kgmol','Propellants','Nitrogen molar mass','kg/mol',1,eps,Inf,'Used for ideal-gas calculations.';
 'residual_fraction','Propellant loading','Residual propellant fraction','fraction',1,0,1-eps,'Fraction left in the tanks at burnout.';
 'ox_temp_k','Pressures','LOX temperature','K',1,eps,Inf,'Liquid temperature for ullage heat transfer.';
 'fuel_temp_k','Pressures','Jet-A temperature','K',1,eps,Inf,'Liquid temperature for ullage heat transfer.';
 'ullage_fraction_ox','Propellant loading','LOX ullage fraction','fraction',1,eps,1-eps,'Initial gas fraction of tank volume.';
 'ullage_fraction_fuel','Propellant loading','Jet-A ullage fraction','fraction',1,eps,1-eps,'Initial gas fraction of tank volume.';
 'p_op_ox_tank_pa','Pressures','LOX tank setpoint','psia',C.PSI_TO_PA,eps,Inf,'Absolute tank operating pressure.';
 'p_op_fuel_tank_pa','Pressures','Jet-A tank setpoint','psia',C.PSI_TO_PA,eps,Inf,'Absolute tank operating pressure.';
 'p_fill_ambient_pa','Pressures','Fill-site ambient pressure','kPa absolute',1000,eps,Inf,'Added to the cylinder gauge pressure.';
 'p_storage_gauge_pa','Pressures','Nitrogen fill pressure','psig',C.PSI_TO_PA,eps,Inf,'Gauge pressure; use actual cylinder service limits.';
 'p_storage_pressurant_pa','Pressures','Nitrogen storage pressure','psia',C.PSI_TO_PA,eps,Inf,'Absolute storage pressure for the Taipan model.';
 'pressurant_fill_temp_k','Pressures','Nitrogen fill temperature','K',1,eps,Inf,'Initial bottle gas temperature.';
 'standard_temperature_k','Flow conversion','Standard-flow temperature','K',1,eps,Inf,'Defines the standard volume basis for SCFM.';
 'standard_pressure_pa','Flow conversion','Standard-flow pressure','kPa absolute',1000,eps,Inf,'Defines the standard volume basis for SCFM.';
 'use_cots_tank','Nitrogen bottle','Use purchased cylinder','true/false',1,0,1,'False selects the existing custom COPV model; disable automatic burn first.';
 'pressurant_tank_name','Nitrogen bottle','Cylinder name','text',1,0,Inf,'Name only; dimensions below control the calculation.';
 'cots_tank_mass_kg','Nitrogen bottle','Empty assembly mass','kg',1,eps,Inf,'Total cylinder plus valve, excluding nitrogen. For extra payload or hardware weight, use Added vehicle mass under Vehicle mass.';
 'cots_tank_volume_m3','Nitrogen bottle','Water volume','L',0.001,eps,Inf,'Internal cylinder capacity.';
 'cots_tank_outer_diameter_m','Nitrogen bottle','Outer diameter','in',C.IN_TO_M,eps,Inf,'Assembly radial fit.';
 'cots_tank_length_m','Nitrogen bottle','Assembly length','in',C.IN_TO_M,eps,Inf,'Include the installed valve envelope.';
 'cots_tank_wall_thickness_m','Nitrogen bottle','Estimated wall thickness','mm',C.MM_TO_M,eps,Inf,'Thermal geometry estimate, not a strength certification.';
 'cots_tank_valve_mass_kg','Nitrogen bottle','Estimated valve mass','kg',1,0,Inf,'Already included in Empty assembly mass. Subtracted from that total to obtain wall thermal mass; must be smaller than the assembly mass. For extra vehicle weight, use Added vehicle mass.';
 'd_vehicle_outer_m','Geometry and gaps','Vehicle outer diameter','in',C.IN_TO_M,eps,Inf,'Scorpion outer diameter before wall and clearance deductions.';
 'd_tank_outer_m','Geometry and gaps','Tank outer diameter','in',C.IN_TO_M,eps,Inf,'Primary diameter input for the Taipan model.';
 'wall_thickness_m','Geometry and gaps','Airframe wall thickness','in',C.IN_TO_M,0,Inf,'Radial wall thickness.';
 'inner_clearance_m','Geometry and gaps','Tank radial clearance','in',C.IN_TO_M,0,Inf,'Clearance on each side of the tank.';
 'gap_lox_fuel_m','Geometry and gaps','LOX to Jet-A gap','in',C.IN_TO_M,0,Inf,'Active axial gap; LOX is the bottom tank.';
 'gap_fuel_pres_m','Geometry and gaps','Jet-A to nitrogen gap','in',C.IN_TO_M,0,Inf,'Active axial gap; nitrogen is the top tank.';
 'l_engine_m','Future layout','Engine length','in',C.IN_TO_M,0,Inf,'Not included in sizing or flight.';
 'gap_engine_lox_m','Future layout','Engine-bay space below LOX','in',C.IN_TO_M,0,Inf,'Not included in sizing or flight.';
 'l_avionics_bay_m','Future layout','Avionics above nitrogen','in',C.IN_TO_M,0,Inf,'Not included in sizing or flight.';
 'l_recovery_bay_m','Future layout','Recovery above avionics','in',C.IN_TO_M,0,Inf,'Not included in sizing or flight.';
 'l_nose_cone_m','Future layout','Nose cone above recovery','in',C.IN_TO_M,0,Inf,'Not included in sizing or flight.';
 'prescribe_t','Tank construction','Use entered wall thicknesses','0/1',1,0,1,'0 calculates wall thicknesses; 1 uses the values entered below.';
 't_cyl_ox_prescribed_m','Tank construction','LOX wall thickness','in',C.IN_TO_M,eps,Inf,'Used only when entered wall thicknesses are enabled.';
 't_cyl_fuel_prescribed_m','Tank construction','Jet-A wall thickness','in',C.IN_TO_M,eps,Inf,'Used only when entered wall thicknesses are enabled.';
 't_pressurant_prescribed_m','Tank construction','COPV wall thickness','in',C.IN_TO_M,eps,Inf,'Custom COPV only; used when entered wall thicknesses are enabled.';
 'safety_factor','Tank construction','Pressure-vessel safety factor','ratio',1,1,Inf,'Factor applied in wall sizing.';
 'corrosion_allowance_m','Tank construction','Corrosion allowance','mm',C.MM_TO_M,0,Inf,'Additional wall allowance.';
 'joint_efficiency_ox_tank','Tank construction','LOX joint efficiency','ratio',1,eps,1,'Material/joint assumption.';
 'joint_efficiency_fuel_tank','Tank construction','Jet-A joint efficiency','ratio',1,eps,1,'Material/joint assumption.';
 'joint_efficiency_pressurant_tank','Tank construction','COPV joint efficiency','ratio',1,eps,1,'Custom vessel assumption.';
 'material_density_ox_kgm3','Materials','LOX tank material density','kg/m^3',1,eps,Inf,'Review against selected material.';
 'material_allowable_stress_ox_pa','Materials','LOX tank allowable stress','MPa',1e6,eps,Inf,'Review material allowable and temperature.';
 'material_density_fuel_kgm3','Materials','Jet-A tank material density','kg/m^3',1,eps,Inf,'Review against selected material.';
 'material_allowable_stress_fuel_pa','Materials','Jet-A tank allowable stress','MPa',1e6,eps,Inf,'Review material allowable and temperature.';
 'material_density_liner_kgm3','Materials','COPV liner density','kg/m^3',1,eps,Inf,'Custom vessel only.';
 't_liner_m','Materials','COPV liner thickness','mm',C.MM_TO_M,0,Inf,'Custom vessel only.';
 'material_density_pressurant_kgm3','Materials','COPV material density','kg/m^3',1,eps,Inf,'Custom vessel only.';
 'material_allowable_stress_pressurant_pa','Materials','COPV allowable stress','MPa',1e6,eps,Inf,'Custom vessel only.';
 'use_thermal_model','Thermal model','Enable thermal model','true/false',1,0,1,'Automatic burn sizing requires this model.';
 'use_blowdown_model','Thermal model','Enable coupled bottle blowdown','true/false',1,0,1,'Automatic burn sizing requires this model.';
 'h_convection_ox_wm2k','Thermal model','LOX ullage convection','W/(m^2 K)',1,0,Inf,'Gas-to-liquid heat transfer estimate.';
 'h_convection_fuel_wm2k','Thermal model','Jet-A ullage convection','W/(m^2 K)',1,0,Inf,'Gas-to-liquid heat transfer estimate.';
 'cp_n2_jkgk','Thermal model','Nitrogen cp','J/(kg K)',1,eps,Inf,'Constant specific heat at pressure.';
 'cv_n2_jkgk','Thermal model','Nitrogen cv','J/(kg K)',1,eps,Inf,'Constant specific heat at volume.';
 'gamma_n2','Thermal model','Nitrogen gamma','ratio',1,1,Inf,'Ideal-gas specific heat ratio.';
 'h_wall_pressurant_wm2k','Thermal model','Bottle wall convection','W/(m^2 K)',1,0,Inf,'Wall-to-gas heat transfer estimate.';
 'c_wall_pressurant_jkgk','Thermal model','Bottle wall specific heat','J/(kg K)',1,eps,Inf,'Effective wall material heat capacity.';
 'dt_thermal_s','Numerical settings','Thermal timestep','s',1,eps,Inf,'Integration timestep.';
 'dt_flight_s','Numerical settings','Flight timestep','s',1,eps,Inf,'Scorpion RK4 timestep.';
 't_flight_max_s','Numerical settings','Flight time horizon','s',1,eps,Inf,'Must exceed burn duration; flight stops at ground crossing.';
};
D = cell2struct(rows, {'field','group','label','unit','scale','minimum','maximum','note'}, 2);
D = D(arrayfun(@(d) isfield(P,d.field), D));
if isfield(P,'c_eff_vac_ideal_ms')
    % These values follow other inputs and must not be independent knobs.
    derived = {'f_thrust_n','i_sp_s','d_tank_outer_m','p_storage_pressurant_pa'};
    D = D(~ismember({D.field},derived));
end
if nargin >= 3, validateEdits(edits,D,P); end
end

function validateEdits(edits,D,defaults)
% Validate saved cases as well as on-screen edits before calling the model.
assert(isstruct(edits) && isscalar(edits),'Case inputs must be a scalar struct.');
aero_fields = {'rasaero_data_0_AoA','rasaero_data_2_AoA','rasaero_data_4_AoA'};
names = fieldnames(edits);
for i = 1:numel(names)
    name = names{i}; value = edits.(name);
    if ismember(name,aero_fields)
        assert(istable(value) && all(ismember({'Mach','CD'},value.Properties.VariableNames)), ...
            'Aerodynamic data must be a table containing Mach and CD.');
        validateattributes(value.Mach,{'numeric'},{'column','finite','nonnegative'});
        validateattributes(value.CD,{'numeric'},{'column','finite','nonnegative'});
        assert(height(value)>=2 && all(diff(value.Mach)>0),'Mach values must increase strictly.');
        continue
    end
    idx = find(strcmp({D.field},name),1);
    assert(~isempty(idx),'Unknown or derived input: %s',name);
    d = D(idx);
    if ischar(defaults.(name))
        assert(ischar(value) && isrow(value),'%s must be text.',name);
    elseif islogical(defaults.(name)) || strcmp(name,'prescribe_t')
        assert(isscalar(value) && (islogical(value) || isnumeric(value)) && ...
            ismember(value,[0,1]),'%s must be true/false or 0/1.',name);
    elseif strcmp(name,'t_burn_s') && isnumeric(value) && isscalar(value) && isnan(value)
        continue % Automatic sizing resolves this; prescribed mode rejects it later.
    else
        validateattributes(value,{'numeric'},{'scalar','real','finite', ...
            '>=',d.minimum,'<=',d.maximum},'',name);
    end
end
end
