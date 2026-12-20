function G = n2Load(P, C)
%{
---------------------------------------------------------------------------
n2Load
  Loads the nitrogen property model once per run. Every thermodynamic
  property in the pressurization model comes through the three lookup
  functions that receive this struct:
      n2FromPH(p, h, G)     -> temperature and density from pressure, enthalpy
      n2FromRhoU(rho, u, G) -> temperature and pressure from density, internal energy
      n2FromPT(p, T, G)     -> density, enthalpy, internal energy from pressure, temperature

  Two models are available (P.gas_model):
    'real'  - Tabulated NIST reference equation of state for nitrogen
              (Span et al. 2000) evaluated with CoolProp and stored in
              data/nitrogen_properties.mat. See tools/make_nitrogen_table.py
              for how the table was made and how accurate it is.
    'ideal' - Ideal gas with constant specific heats: p = rho*R*T,
              h = cp*T, u = cv*T, cv = cp - R. Kept so results can be
              compared with the old V3 model and for hand checks.

  The two models use different energy reference points (the table uses
  CoolProp's nitrogen reference state, the ideal model uses zero at 0 K).
  Only DIFFERENCES of h and u are ever used, so this does not matter as
  long as one model is used for a whole run, which runCase guarantees.

Inputs:
  P - [struct] Vehicle inputs (uses P.gas_model, P.cp_n2_jkgk,
               P.pressurant_molar_mass_kgmol)
  C - [struct] Constants from getConstants()

Output:
  G - [struct] Property model passed to the n2From* functions
---------------------------------------------------------------------------
%}

G.model = lower(P.gas_model);

switch G.model
    case 'real'
        % The table lives in data/ at the repository root (one level up
        % from this model/ folder).
        model_root = fileparts(fileparts(mfilename('fullpath')));
        table_file = fullfile(model_root, 'data', 'nitrogen_properties.mat');
        if ~exist(table_file, 'file')
            error('FlightVehicle:MissingPropertyTable', ...
                ['Nitrogen property table not found: %s\n' ...
                 'Regenerate it with tools/make_nitrogen_table.py.'], table_file);
        end
        T = load(table_file);

        % Grids are stored as row vectors; tables in single precision to
        % keep the file small. Convert everything to double once here.
        G.ph_log10p   = double(T.ph_log10p(:)');  % [log10(Pa)] PH table pressure grid
        G.ph_h_jkg    = double(T.ph_h_jkg(:)');   % [J/kg]      PH table enthalpy grid
        G.ph_T_K      = double(T.ph_T_K);         % [K]         T(p, h)
        G.ph_rho_kgm3 = double(T.ph_rho_kgm3);    % [kg/m^3]    rho(p, h)
        G.ru_log10rho = double(T.ru_log10rho(:)');% [log10(kg/m^3)] RU table density grid
        G.ru_u_jkg    = double(T.ru_u_jkg(:)');   % [J/kg]      RU table energy grid
        G.ru_T_K      = double(T.ru_T_K);         % [K]         T(rho, u)
        G.ru_p_pa     = double(T.ru_p_pa);        % [Pa]        p(rho, u)

        G.meta     = T.meta;                       % Source, date, CoolProp version
        G.accuracy = T.accuracy;                   % Stored lookup error statistics
        G.R_jkgk   = double(T.meta.gas_constant_JkgK);       % [J/(kg*K)] ~296.80
        G.T_crit_K = double(T.meta.critical_temperature_K);  % [K]  126.19
        G.p_crit_pa = double(T.meta.critical_pressure_Pa);   % [Pa] 3.3958e6 (492.5 psia)

    case 'ideal'
        G.R_jkgk  = C.r_universal_jmolk / P.pressurant_molar_mass_kgmol; % [J/(kg*K)] ~296.80
        G.cp_jkgk = P.cp_n2_jkgk;           % [J/(kg*K)] Constant cp
        G.cv_jkgk = G.cp_jkgk - G.R_jkgk;   % [J/(kg*K)] Mayer's relation keeps cp, cv, R consistent
        G.meta = struct('source', 'Ideal gas, constant specific heats');

    otherwise
        error('FlightVehicle:UnknownGasModel', ...
            'P.gas_model must be ''real'' or ''ideal'', not ''%s''.', P.gas_model);
end

end
