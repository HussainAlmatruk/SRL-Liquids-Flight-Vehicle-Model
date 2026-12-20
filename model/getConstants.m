function C = getConstants()
%{
---------------------------------------------------------------------------
getConstants
  Returns a struct containing all fixed physical constants and unit
  conversion factors used throughout the Liquid Flight Vehicle model.
  Nothing in this file should ever need to change unless a constant
  definition is being corrected.

  Conversion factors are the exact (defined) values. Each reverse factor
  is written as 1/x of its forward factor so the two can never disagree.

  To use a value from this struct in a calculation:
      C.g_earth_ms2, C.LBF_TO_N, C.PSI_TO_PA, etc.

Output:
  C - [struct] Struct containing all constants and conversion factors
---------------------------------------------------------------------------
%}

% --- Physical Constants ---
C.g_earth_ms2       = 9.80665;       % [m/s^2]     Standard gravity (exact, by definition)
C.r_universal_jmolk = 8.314462618;   % [J/(mol*K)] Universal gas constant (CODATA 2018, exact)

% --- Unit Conversion Factors ---

% Length (1 in = 0.0254 m exactly; 1 ft = 0.3048 m exactly)
C.IN_TO_M = 0.0254;
C.M_TO_IN = 1 / C.IN_TO_M;
C.FT_TO_M = 0.3048;
C.M_TO_FT = 1 / C.FT_TO_M;
C.MM_TO_M = 0.001;
C.M_TO_MM = 1 / C.MM_TO_M;

% Mass (1 lbm = 0.45359237 kg exactly)
C.LBM_TO_KG = 0.45359237;
C.KG_TO_LBM = 1 / C.LBM_TO_KG;

% Force (1 lbf = 1 lbm * standard gravity = 4.4482216152605 N)
C.LBF_TO_N = C.LBM_TO_KG * C.g_earth_ms2;
C.N_TO_LBF = 1 / C.LBF_TO_N;

% Pressure (1 psi = 1 lbf/in^2 = 6894.757293 Pa)
C.PSI_TO_PA = C.LBF_TO_N / C.IN_TO_M^2;
C.PA_TO_PSI = 1 / C.PSI_TO_PA;
C.ATM_TO_PA = 101325;
C.PA_TO_ATM = 1 / C.ATM_TO_PA;
C.BAR_TO_PA = 100000;
C.PA_TO_BAR = 1 / C.BAR_TO_PA;

% Volume
C.M3_TO_FT3 = C.M_TO_FT^3;   % [ft^3 per m^3] Used for SCFM conversions

% Temperature offsets (add to Celsius / Fahrenheit for absolute scales)
C.C_TO_K_OFFSET = 273.15;
C.F_TO_R_OFFSET = 459.67;

% Angle
C.DEG_TO_RAD = pi / 180;
C.RAD_TO_DEG = 1 / C.DEG_TO_RAD;

% Velocity
C.KPH_TO_MS = 1 / 3.6;
C.MS_TO_KPH = 3.6;
C.MPH_TO_MS = 0.44704;
C.MS_TO_MPH = 1 / C.MPH_TO_MS;

end
