function R = AE873D()
%{
---------------------------------------------------------------------------
AE873D
  Data for the Aqua Environment (AE) 873-D pressure regulator, used by
  model/regulatorOutlet.m. This file holds DATA ONLY: no equations.

  TO USE A DIFFERENT REGULATOR: copy this file, rename it (for example
  Regulators/TescomXX.m), replace the numbers below with that regulator's
  flow chart, and set P.regulator_name = 'TescomXX' in the vehicle file.
  Every field below must be present. Nothing else in the model changes.

  SOURCE OF THE FLOW CHART
    AE drawing 1034, "Model 873 series flow chart". The chart gives,
    for each inlet pressure, the outlet pressure reached at each flow when
    the regulator has drooped 10% below its zero/low-flow setting, plus an
    outlet-limited line. Flows are scfm of air at room temperature.
    Digitized Nov 22, 2026. Points were
    auto-traced at 2.5%-of-inlet steps; the last two points of the 500 psig
    curve were read by eye from an 8x zoom because the scan is faint there.

  HOW THE CHART IS READ (see regulatorChartFlow.m)
    Each curve below is a list of [flow_scfm, outlet_psig] points for one
    inlet pressure. For a given inlet and outlet setting, the model finds
    the flow that gives the chart's 10% droop ("q_max10"). Between the
    tabulated inlet pressures it interpolates linearly; each curve is
    first normalized by its inlet pressure (flow/inlet vs outlet/inlet).

  OTHER DATA
    droop_exponent  - How droop grows with flow below q_max10:
                      droop = chart_droop_fraction * (q/q_max10)^n.
                      AE's note on the chart says that for 2-3% droop one
                      should "use one half the maximum flow values". With
                      n = 2, half flow gives 0.5^2 x 10% = 2.5%, matching
                      that note; n = 1 (linear) would give 5%.
    spe_psi_per_1000psi - Supply pressure effect: the outlet setting rises
                      this many psi for every 1,000 psi the inlet falls.
                      The value used here is an estimate for a single-stage
                      regulator. The 873 chart does not specify this value.
    droop_limit     - The model stops the burn when droop passes this.
                      The chart only describes droop up to 10%, so the
                      model is not allowed to rely on behavior beyond it.
---------------------------------------------------------------------------
%}

R.name = 'AE 873-D';
R.source = 'AE drawing 1034 "Model 873 series flow chart", digitized 2026-11-22';

% --- Chart curves: one per inlet pressure [psig] ---
% Each row is [flow_scfm, outlet_psig] at 10% droop below the setting.
R.chart_inlet_psig = [500, 1500, 3000];
R.chart_curves = { ...
    [0 490; 12.2 475; 24.5 462.5; 49.0 450; 76.5 437.5; 88.8 425; 107.1 412.5; ...
     119.4 400; 128.6 387.5; 140.8 375; 146.9 362.5; 156.1 350; 162.2 337.5; ...
     168.4 325; 171.4 312.5; 178 280; 184 247], ...
    [0 1475; 15.3 1462.5; 49.0 1425; 104.1 1387.5; 162.2 1350; 208.2 1312.5; ...
     254.1 1275; 287.8 1237.5; 321.4 1200; 349.0 1162.5; 373.5 1125; 394.9 1087.5; ...
     413.3 1050; 428.6 1012.5; 443.9 975; 456.1 937.5; 465.3 900; 477.6 862.5; ...
     483.7 825; 486.7 787.5; 486.7 750; 488.3 712.5; 491.3 675; 496 633], ...
    [0 2927; 12.2 2925; 70.4 2850; 134.7 2775; 208.2 2700; 278.6 2625; 352.0 2550; ...
     416.3 2475; 483.7 2400; 541.8 2325; 596.9 2250; 649.0 2175; 694.9 2100; ...
     737.8 2025; 774.5 1950; 811.2 1875; 838.8 1800; 866.3 1725; 890.8 1650; ...
     909.2 1575; 924.5 1500; 938.3 1425; 942.9 1350; 945.9 1275; 947 1225]};

% Outlet-limited line on the chart: q_max10 can never exceed this.
R.outlet_limit_scfm_per_psig = 0.790;   % [scfm/psig] Fitted to the scan

% --- Droop behavior ---
R.chart_droop_fraction = 0.10;   % [fraction] The chart's curves are drawn at 10% droop
R.droop_exponent       = 2;      % [-] Quadratic, from AE's "half flow -> 2-3%" note (see header)
R.droop_limit          = 0.10;   % [fraction] Stop the burn beyond the chart's range
R.spe_psi_per_1000psi  = 3;      % [psi per 1000 psi] ESTIMATE

% --- Chart flow basis ---
% The chart is in scfm of AIR at room temperature. The model converts
% nitrogen mass flow to scfm at P.standard_* conditions and uses it
% directly; the air/nitrogen difference (about 2% through the same
% opening) and the cold-inlet-gas effect are not credited.
R.flow_basis = 'scfm air, room temperature';

end
