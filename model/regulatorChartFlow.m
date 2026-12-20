function q_max10_scfm = regulatorChartFlow(p_in_psig, p_set_psig, R)
%{
---------------------------------------------------------------------------
regulatorChartFlow
  Reads the regulator's flow chart: the flow at which the regulator has
  drooped by the chart's droop fraction (10% for the AE 873-D), for a given
  inlet pressure and outlet setting. Called "q_max10" below.

  Flow-chart interpolation:
    1. Normalize each digitized curve by its inlet pressure:
          flow ratio   g = q / p_in
          outlet ratio r = p_out / p_in
       Normalizing lets one curve shape be scaled to nearby inlets.
    2. For the requested outlet ratio r = p_set / p_in, read g from the
       curve(s) by linear interpolation:
          - r at or above the curve's first point -> no flow (g = 0)
          - r below the curve's last point -> the curve's last flow ratio
    3. Between two tabulated inlet pressures, blend the two curves'
       g values linearly in inlet pressure. Below the lowest or above the
       highest tabulated inlet, use the nearest curve's normalized shape.
    4. q_max10 = p_in * g, capped by the chart's outlet-limited line:
          q_max10 <= K_line * p_set

  Gauge pressures are used throughout because the chart is drawn in psig.

Inputs:
  p_in_psig  - [psig] Regulator inlet (bottle) pressure
  p_set_psig - [psig] Outlet setting (zero/low-flow outlet pressure)
  R          - [struct] Regulator data, e.g. from Regulators/AE873D.m

Output:
  q_max10_scfm - [scfm] Flow that produces the chart's droop fraction
---------------------------------------------------------------------------
%}

if p_in_psig <= p_set_psig
    q_max10_scfm = 0;   % No pressure difference: the regulator cannot flow
    return
end

r = p_set_psig / p_in_psig;     % Outlet ratio asked for
pins = R.chart_inlet_psig;      % Tabulated inlet pressures [psig], ascending

if p_in_psig <= pins(1)
    g = curveFlowRatio(R.chart_curves{1}, pins(1), r);
elseif p_in_psig >= pins(end)
    g = curveFlowRatio(R.chart_curves{end}, pins(end), r);
else
    k = find(pins <= p_in_psig, 1, 'last');            % Curve just below
    w = (p_in_psig - pins(k)) / (pins(k+1) - pins(k)); % 0 at curve k, 1 at k+1
    g = (1 - w) * curveFlowRatio(R.chart_curves{k},   pins(k),   r) + ...
             w  * curveFlowRatio(R.chart_curves{k+1}, pins(k+1), r);
end

q_from_curve = p_in_psig * g;                              % [scfm]
q_from_line  = R.outlet_limit_scfm_per_psig * p_set_psig;  % [scfm] Outlet-limited line
q_max10_scfm = min(q_from_curve, q_from_line);

end

% =========================================================================
% Local helper: normalized flow ratio g = q/p_in at outlet ratio r for one
% digitized curve. Curve rows are [flow_scfm, outlet_psig].
% =========================================================================
function g = curveFlowRatio(curve, p_in_curve_psig, r)
flow_ratio   = curve(:,1) / p_in_curve_psig;   % Rises along the curve
outlet_ratio = curve(:,2) / p_in_curve_psig;   % Falls along the curve
if r >= outlet_ratio(1)
    g = 0;                        % Outlet asked for is above the no-flow point
elseif r <= outlet_ratio(end)
    g = flow_ratio(end);          % Beyond the last digitized point: hold the last value
else
    % interp1 needs ascending x, so flip both columns.
    g = interp1(flipud(outlet_ratio), flipud(flow_ratio), r, 'linear');
end
end
