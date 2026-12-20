function reg = regulatorOutlet(p_in_pa, mdot_kgs, P, C)
%{
---------------------------------------------------------------------------
regulatorOutlet
  Outlet pressure of the pressurant regulator for a given inlet (bottle)
  pressure and nitrogen flow. The outlet TEMPERATURE is found separately
  by the caller (throttling keeps enthalpy constant, so the outlet state
  is the outlet pressure at the bottle's enthalpy; see simulatePressurization).

  Two models (P.regulator_model):

  'chart' - Uses the regulator's flow chart (P.regulator, loaded from
            Regulators/<P.regulator_name>.m).
     1. Outlet setting (the outlet pressure at zero/low flow). It starts at
        the lock-up setting and rises with the supply pressure effect (SPE)
        as the bottle empties:
           p_set = p_lockup + SPE * (p_fill - p_in) / 1000 psi
     2. Chart capacity at this inlet and setting (regulatorChartFlow):
           q_max10 = flow at which the chart shows 10% droop
     3. Droop at the actual flow q (converted to scfm):
           droop = droop_chart * (q / q_max10)^n        (n = 2, see AE873D.m)
     4. Outlet pressure, with droop measured on the GAUGE setting because
        the chart is drawn in psig:
           p_out,gauge = p_set,gauge * (1 - droop)
        and never above the inlet pressure.

  'ideal' - A perfect regulator: the outlet stays at the lock-up setting
            until the bottle falls to (outlet + P.p_regulator_margin_pa).
            Matches the old V3 model's assumption; kept for comparison.

Inputs:
  p_in_pa  - [Pa absolute] Regulator inlet pressure (bottle pressure)
  mdot_kgs - [kg/s]        Nitrogen flow through the regulator
  P        - [struct] Inputs (regulator settings, ambient, SCFM factor)
  C        - [struct] Constants

Output:
  reg - [struct] with fields
        p_out_pa      [Pa abs] Outlet pressure
        p_set_pa      [Pa abs] Zero/low-flow outlet setting at this inlet pressure
        droop         [-]      Fractional droop below the setting (gauge basis)
        q_scfm        [scfm]   Flow expressed in standard cubic feet per minute
        q_max10_scfm  [scfm]   Chart flow for 10% droop (NaN for 'ideal')
        can_flow      [logical] false when the bottle can no longer drive flow
---------------------------------------------------------------------------
%}

p_amb_pa = P.p_ambient_launch_pa;           % Gauge pressures are referenced to the launch site
reg.q_scfm = mdot_kgs * P.scfm_per_kgs;     % [scfm] Flow on the chart's basis

switch lower(P.regulator_model)
    case 'ideal'
        reg.p_set_pa     = P.p_regulator_lockup_pa;
        reg.p_out_pa     = P.p_regulator_lockup_pa;
        reg.droop        = 0;
        reg.q_max10_scfm = NaN;
        reg.can_flow     = p_in_pa >= reg.p_out_pa + P.p_regulator_margin_pa;

    case 'chart'
        R = P.regulator;

        % 1. Setting rises as the bottle empties (supply pressure effect).
        inlet_drop_psi = (P.p_storage_pressurant_pa - p_in_pa) * C.PA_TO_PSI;     % [psi] Bottle drop since fill
        p_set_psig = (P.p_regulator_lockup_pa - p_amb_pa) * C.PA_TO_PSI ...
                     + R.spe_psi_per_1000psi * inlet_drop_psi / 1000;              % [psig]
        p_in_psig  = (p_in_pa - p_amb_pa) * C.PA_TO_PSI;                           % [psig]

        % 2. Chart capacity at this inlet pressure and setting.
        reg.q_max10_scfm = regulatorChartFlow(p_in_psig, p_set_psig, R);

        % 3. Droop at the actual flow.
        if reg.q_max10_scfm > 0
            reg.droop = R.chart_droop_fraction * (reg.q_scfm / reg.q_max10_scfm)^R.droop_exponent;
        elseif reg.q_scfm > 0
            reg.droop = Inf;   % Flow demanded but the chart allows none
        else
            reg.droop = 0;
        end

        % 4. Outlet pressure (gauge droop), limited to the inlet pressure.
        p_out_psig   = p_set_psig * (1 - min(reg.droop, 1));
        reg.p_set_pa = p_set_psig * C.PSI_TO_PA + p_amb_pa;
        reg.p_out_pa = min(p_out_psig * C.PSI_TO_PA + p_amb_pa, p_in_pa);
        reg.can_flow = p_in_pa > reg.p_out_pa;

    otherwise
        error('FlightVehicle:UnknownRegulatorModel', ...
            'P.regulator_model must be ''chart'' or ''ideal'', not ''%s''.', P.regulator_model);
end

end
