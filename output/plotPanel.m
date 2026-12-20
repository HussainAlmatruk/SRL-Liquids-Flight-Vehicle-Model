function plotPanel(ax, panel, R, SENS)
%{
---------------------------------------------------------------------------
plotPanel
  Draws ONE named plot into the axes ax. The main script (plotResults) and
  the UI both use this file, so a plot looks the same in both places and
  there is one place to change it.

  Only basic plotting commands are used (plot, patch, text, barh, legend),
  so the plots work in any MATLAB version without toolboxes, in UI axes,
  and in GNU Octave.

  PANELS (name: what it shows)
    Design burn (tanks sized for the solved burn, limits on)
      'bottle_pressure'  bottle pressure and regulator outlet pressure
      'tank_pressure'    regulator outlet, both tank pressures, required
                         pressures, tank pressure at the droop limit
      'droop'            regulator droop [%] with the chart limit
      'temperatures'     bottle gas and wall, regulator outlet, ullages,
                         LOX tank exposed wall
      'nitrogen_mass'    nitrogen in the bottle and in each ullage
      'flow'             regulator flow and the chart's capacity at 10% droop
      'heat'             heat into each ullage from the wall and liquid
    What-if (tanks sized for t_burn_max_s, limits OFF)
      'whatif_pressure'  tank pressures with each limit marked
      'whatif_droop'     droop, extrapolated past the chart limit
      'whatif_bottle'    bottle and outlet pressure to the cap
    Vehicle and flight
      'stack'            every section to scale, liquid levels, length limit
      'mass_breakdown'   liftoff mass by item
      'burn_limits'      longest burn allowed by each limit
      'altitude', 'velocity', 'acceleration', 'dynamic_pressure', 'mach'
    Sensitivity (needs SENS from runSensitivity)
      'sensitivity_tornado', 'sensitivity_h_sweep'

Inputs:
  ax    - axes handle (figure axes or UI axes)
  panel - [char] Panel name from the list above
  R     - [struct] Result of runCase
  SENS  - [struct, optional] Result of runSensitivity
---------------------------------------------------------------------------
%}
if nargin < 4, SENS = []; end
% Start from a clean axes: the same axes are redrawn after every UI run,
% and some panels change the scale, tick labels or aspect ratio.
cla(ax);  legend(ax, 'off');  axis(ax, 'normal');
set(ax, 'XScale', 'linear', 'YDir', 'normal', 'XLimMode', 'auto', 'YLimMode', 'auto', ...
        'XTickMode', 'auto', 'YTickMode', 'auto', 'XTickLabelMode', 'auto', 'YTickLabelMode', 'auto');
hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
C = R.C;  P = R.P;
col = colors();

switch panel
    %% ------------------------------------------------------------------
    case 'bottle_pressure'
        T = R.T;  psi = C.PA_TO_PSI;
        h1 = plot(ax, T.t_s, T.p_bottle_pa*psi, '-', 'Color', col.n2, 'LineWidth', 2);
        h2 = plot(ax, T.t_s, T.p_reg_out_pa*psi, '-', 'Color', col.reg, 'LineWidth', 1.5);
        legend(ax, [h1 h2], {'Bottle', 'Regulator outlet'}, 'Location', 'northeast');
        labels(ax, 'Time [s]', 'Pressure [psia]', 'Nitrogen bottle (design burn)');

    case 'tank_pressure'
        T = R.T;  psi = C.PA_TO_PSI;  t_range = [T.t_s(1) T.t_s(end)];
        h1 = plot(ax, T.t_s, T.p_reg_out_pa*psi, '-', 'Color', col.reg, 'LineWidth', 1.5);
        h2 = plot(ax, T.t_s, T.p_tank_pa(1,:)*psi, '-', 'Color', col.lox, 'LineWidth', 2);
        h3 = plot(ax, T.t_s, T.p_tank_pa(2,:)*psi, '-', 'Color', col.fuel, 'LineWidth', 2);
        % Open markers distinguish LOX when the two tank traces coincide.
        marker_idx = unique(round(linspace(1, numel(T.t_s), min(9, numel(T.t_s)))));
        plot(ax, T.t_s(marker_idx), T.p_tank_pa(1,marker_idx)*psi, 'o', 'Color', col.lox, ...
             'MarkerSize', 4, 'HandleVisibility', 'off');
        h4 = hline(ax, T.p_required_pa(1)*psi, t_range, '--', col.lox);
        h5 = hline(ax, T.p_required_pa(2)*psi, t_range, '--', col.fuel);
        h = [h1 h2 h3 h4 h5];
        names = {'Regulator outlet', 'LOX tank', 'Jet-A tank', 'LOX required', 'Jet-A required'};
        if strcmpi(P.regulator_model, 'chart')
            h(end+1) = hline(ax, P.p_tank_at_droop_limit_pa*psi, t_range, ':', col.limit);
            names{end+1} = 'Tank pressure at droop limit';
        end
        legend(ax, h, names, 'Location', 'northeast');
        labels(ax, 'Time [s]', 'Pressure [psia]', 'Tank pressures (design burn)');

    case 'droop'
        T = R.T;
        h1 = plot(ax, T.t_s, 100*T.droop, '-', 'Color', col.reg, 'LineWidth', 2);
        h = h1;  names = {'Droop'};
        if strcmpi(P.regulator_model, 'chart')
            h(end+1) = hline(ax, 100*P.regulator.droop_limit, [T.t_s(1) T.t_s(end)], '--', col.limit);
            names{end+1} = 'Chart limit';
        end
        ylim(ax, [0, 12]);
        legend(ax, h, names, 'Location', 'northwest');
        labels(ax, 'Time [s]', 'Droop below setting [%]', sprintf('Regulator droop (%s)', P.regulator.name));

    case 'temperatures'
        T = R.T;
        h = [plot(ax, T.t_s, T.T_bottle_K, '-', 'Color', col.n2, 'LineWidth', 2), ...
             plot(ax, T.t_s, T.T_bottle_wall_K, '--', 'Color', col.n2, 'LineWidth', 1.2), ...
             plot(ax, T.t_s, T.T_reg_out_K, '-', 'Color', col.reg, 'LineWidth', 1.2), ...
             plot(ax, T.t_s, T.T_ullage_K(1,:), '-', 'Color', col.lox, 'LineWidth', 2), ...
             plot(ax, T.t_s, T.T_ullage_K(2,:), '-', 'Color', col.fuel, 'LineWidth', 2), ...
             plot(ax, T.t_s, T.T_wall_mean_K(1,:), '--', 'Color', col.lox, 'LineWidth', 1.2)];
        h(end+1) = hline(ax, P.ox_temp_k, [T.t_s(1) T.t_s(end)], ':', col.lox);
        legend(ax, h, {'Bottle gas', 'Bottle wall', 'Regulator outlet', 'Nitrogen gas above LOX', ...
                       'Nitrogen gas above Jet-A', 'Exposed LOX wall (band mean)', 'Liquid oxygen (input)'}, 'Location', 'northeast');
        labels(ax, 'Time [s]', 'Temperature [K]', 'Temperatures (design burn)');

    case 'nitrogen_mass'
        T = R.T;
        h = [plot(ax, T.t_s, T.m_bottle_kg, '-', 'Color', col.n2, 'LineWidth', 2), ...
             plot(ax, T.t_s, T.m_ullage_kg(1,:), '-', 'Color', col.lox, 'LineWidth', 2), ...
             plot(ax, T.t_s, T.m_ullage_kg(2,:), '-', 'Color', col.fuel, 'LineWidth', 2)];
        % The onboard ledger includes nitrogen assigned to the liquid.
        h(end+1) = hline(ax, R.S.n2.m_onboard_kg, [T.t_s(1) T.t_s(end)], ':', col.structure);
        legend(ax, h, {'In bottle', 'In LOX ullage', 'In Jet-A ullage', 'Total onboard at ignition (reference)'}, 'Location', 'east');
        labels(ax, 'Time [s]', 'Nitrogen mass [kg]', 'Where the nitrogen is (design burn)');

    case 'flow'
        T = R.T;
        h = plot(ax, T.t_s, T.q_scfm, '-', 'Color', col.reg, 'LineWidth', 2);
        names = {'Flow through regulator'};
        if strcmpi(P.regulator_model, 'chart')
            h(2) = plot(ax, T.t_s, T.q_max10_scfm, '--', 'Color', col.limit, 'LineWidth', 1.2);
            names{2} = 'Chart flow at 10% droop';
        end
        legend(ax, h, names, 'Location', 'northeast');
        labels(ax, 'Time [s]', 'Flow [scfm]', 'Regulator flow (design burn)');

    case 'heat'
        T = R.T;
        h = [plot(ax, T.t_s, T.Q_wall_W(1,:)/1000, '-', 'Color', col.lox, 'LineWidth', 2), ...
             plot(ax, T.t_s, T.Q_surface_W(1,:)/1000, '--', 'Color', col.lox, 'LineWidth', 1.5), ...
             plot(ax, T.t_s, T.Q_wall_W(2,:)/1000, '-', 'Color', col.fuel, 'LineWidth', 2), ...
             plot(ax, T.t_s, T.Q_surface_W(2,:)/1000, '--', 'Color', col.fuel, 'LineWidth', 1.5)];
        legend(ax, h, {'LOX: wall to gas', 'LOX: liquid surface to gas', ...
                       'Jet-A: wall to gas', 'Jet-A: liquid surface to gas'}, 'Location', 'northeast');
        labels(ax, 'Time [s]', 'Heat into ullage gas [kW] (negative = gas cooled)', 'Ullage heat transfer (design burn)');

    %% ------------------------------------------------------------------
    case 'whatif_pressure'
        if noWhatIf(ax, R), return, end
        T = R.T_whatif;  psi = C.PA_TO_PSI;  t_range = [T.t_s(1) T.t_s(end)];
        h = [plot(ax, T.t_s, T.p_reg_out_pa*psi, '-', 'Color', col.reg, 'LineWidth', 1.5), ...
             plot(ax, T.t_s, T.p_tank_pa(1,:)*psi, '-', 'Color', col.lox, 'LineWidth', 2), ...
             plot(ax, T.t_s, T.p_tank_pa(2,:)*psi, '-', 'Color', col.fuel, 'LineWidth', 2), ...
             hline(ax, T.p_required_pa(1)*psi, t_range, '--', col.lox), ...
             hline(ax, T.p_required_pa(2)*psi, t_range, '--', col.fuel)];
        names = {'Regulator outlet', 'LOX tank', 'Jet-A tank', 'LOX required', 'Jet-A required'};
        limitMarkers(ax, T, R.B);
        legend(ax, h, names, 'Location', 'southwest');
        labels(ax, 'Time [s]', 'Pressure [psia]', ...
               sprintf('What-if: tanks sized for %.0f s, burning past the limits', P.t_burn_max_s));

    case 'whatif_droop'
        if noWhatIf(ax, R), return, end
        T = R.T_whatif;
        h = plot(ax, T.t_s, 100*T.droop, '-', 'Color', col.reg, 'LineWidth', 2);
        names = {'Droop'};
        if strcmpi(P.regulator_model, 'chart')
            beyond = T.droop > P.regulator.droop_limit;
            if any(beyond)
                d = 100*T.droop;  d(~beyond) = NaN;
                h(end+1) = plot(ax, T.t_s, d, '-', 'Color', col.limit, 'LineWidth', 2.5);
                names{end+1} = 'Extrapolated past the chart';
            end
            h(end+1) = hline(ax, 100*P.regulator.droop_limit, [T.t_s(1) T.t_s(end)], '--', col.limit);
            names{end+1} = 'Chart limit';
        end
        limitMarkers(ax, T, R.B);
        legend(ax, h, names, 'Location', 'northwest');
        labels(ax, 'Time [s]', 'Droop below setting [%]', 'What-if: regulator droop');

    case 'whatif_bottle'
        if noWhatIf(ax, R), return, end
        T = R.T_whatif;  psi = C.PA_TO_PSI;
        h = [plot(ax, T.t_s, T.p_bottle_pa*psi, '-', 'Color', col.n2, 'LineWidth', 2), ...
             plot(ax, T.t_s, T.p_reg_out_pa*psi, '-', 'Color', col.reg, 'LineWidth', 1.5)];
        limitMarkers(ax, T, R.B);
        legend(ax, h, {'Bottle', 'Regulator outlet'}, 'Location', 'northeast');
        labels(ax, 'Time [s]', 'Pressure [psia]', 'What-if: nitrogen bottle');

    %% ------------------------------------------------------------------
    case 'stack'
        drawStack(ax, R, col);

    case 'mass_breakdown'
        m = R.S.mass;
        names = {'LOX tank', 'Jet-A tank', 'N2 bottle', 'LOX', 'Jet-A', 'Nitrogen gas', ...
                 'Misc + plumbing', 'Added dry mass'};
        values = [m.lox_tank_kg, m.fuel_tank_kg, m.n2_bottle_kg, m.lox_kg, m.fuel_kg, ...
                  m.nitrogen_kg, m.misc_plumbing_kg, m.added_kg];
        barh(ax, values, 'FaceColor', col.structure);
        set(ax, 'YTick', 1:numel(names), 'YTickLabel', names, 'YDir', 'reverse');
        for k = 1:numel(values)
            text(values(k), k, sprintf('  %.2f kg', values(k)), 'Parent', ax, 'VerticalAlignment', 'middle');
        end
        xlim(ax, [0, 1.25*max(values)]);
        labels(ax, 'Mass [kg]', '', sprintf('Liftoff mass %.1f kg, burnout %.1f kg', R.S.m_total_kg, R.S.m_final_kg));

    case 'burn_limits'
        B = R.B;
        names  = {'Liftoff TWR', 'Stack length', 'Pressurant system', 'Search cap'};
        values = [B.t_max_twr_s, B.t_max_length_s, B.t_max_gas_s, B.t_cap_s];
        shown = values;  shown(isinf(shown) | isnan(shown)) = B.t_cap_s;   % Not reached: draw to the cap
        barh(ax, shown, 'FaceColor', col.structure);
        set(ax, 'YTick', 1:4, 'YTickLabel', names, 'YDir', 'reverse');
        for k = 1:4
            if isinf(values(k)), txt = sprintf('  > %.1f s (not reached)', B.t_cap_s);
            elseif isnan(values(k)), txt = '  not searched';
            else, txt = sprintf('  %.2f s', values(k)); end
            text(shown(k), k, txt, 'Parent', ax, 'VerticalAlignment', 'middle');
        end
        vline(ax, B.t_burn_s, '--', col.limit);
        xlim(ax, [0, 1.45*B.t_cap_s]);
        labels(ax, 'Longest burn allowed [s]', '', sprintf('Burn %.2f s, set by: %s', B.t_burn_s, B.limiting_constraint));

    case 'altitude'
        F = R.F;
        trace = plot(ax, F.t_s, F.altitude_m*C.M_TO_FT/1000, '-', 'Color', col.flight, 'LineWidth', 2);
        peak = plot(ax, F.t_apogee_s, F.h_max_m*C.M_TO_FT/1000, 'o', 'Color', col.limit, 'MarkerFaceColor', col.limit);
        text(F.t_apogee_s, F.h_max_m*C.M_TO_FT/1000, sprintf('  apogee %.0f ft AGL', F.h_max_m*C.M_TO_FT), ...
             'Parent', ax, 'VerticalAlignment', 'bottom');
        burn = vline(ax, R.S.t_burn_s, '--', col.structure);
        legend(ax, [trace peak burn], {'Altitude','Apogee','Design burnout'}, 'Location', 'northeast');
        labels(ax, 'Time [s]', 'Altitude above launch [kft]', 'Altitude');

    case 'velocity'
        F = R.F;
        trace = plot(ax, F.t_s, F.velocity_ms, '-', 'Color', col.flight, 'LineWidth', 2);
        burn = vline(ax, R.S.t_burn_s, '--', col.structure);
        legend(ax, [trace burn], {'Velocity','Design burnout'}, 'Location', 'northeast');
        labels(ax, 'Time [s]', 'Vertical velocity [m/s]', sprintf('Velocity (tower exit %.1f m/s)', F.v_tower_exit_ms));

    case 'acceleration'
        F = R.F;
        trace = plot(ax, F.t_s, F.acceleration_ms2 / C.g_earth_ms2, '-', 'Color', col.flight, 'LineWidth', 2);
        burn = vline(ax, R.S.t_burn_s, '--', col.structure);
        legend(ax, [trace burn], {'Acceleration','Design burnout'}, 'Location', 'northeast');
        labels(ax, 'Time [s]', 'Acceleration [g]', 'Acceleration');

    case 'dynamic_pressure'
        F = R.F;
        trace = plot(ax, F.t_s, F.dynamic_pressure_pa/1000, '-', 'Color', col.flight, 'LineWidth', 2);
        burn = vline(ax, R.S.t_burn_s, '--', col.structure);
        legend(ax, [trace burn], {'Dynamic pressure','Design burnout'}, 'Location', 'northeast');
        labels(ax, 'Time [s]', 'Dynamic pressure [kPa]', sprintf('Dynamic pressure (max %.1f kPa)', F.maxq_pa/1000));

    case 'mach'
        F = R.F;
        trace = plot(ax, F.t_s, F.mach, '-', 'Color', col.flight, 'LineWidth', 2);
        burn = vline(ax, R.S.t_burn_s, '--', col.structure);
        legend(ax, [trace burn], {'Mach','Design burnout'}, 'Location', 'northeast');
        labels(ax, 'Time [s]', 'Mach number', sprintf('Mach (max %.2f)', F.mach_max));

    %% ------------------------------------------------------------------
    case 'sensitivity_tornado'
        if isempty(SENS), noData(ax, 'Run the sensitivity study to see this plot.'); return, end
        n = numel(SENS.label);
        base = SENS.baseline_s;
        for k = 1:n
            y = n - k + 1;
            lo = SENS.t_low_s(k);  hi = SENS.t_high_s(k);
            polygon(ax, [base lo lo base], y + [0.02 0.02 0.30 0.30], ...
                  'FaceColor', col.lox, 'EdgeColor', 'none');
            polygon(ax, [base hi hi base], y + [-0.30 -0.30 -0.02 -0.02], ...
                  'FaceColor', col.n2, 'EdgeColor', 'none');
            text(lo, y+0.16, sprintf(' %g ', SENS.low(k)), 'Parent', ax, 'FontSize', 8, ...
                 'HorizontalAlignment', ternary(lo < base, 'right', 'left'));
            text(hi, y-0.16, sprintf(' %g ', SENS.high(k)), 'Parent', ax, 'FontSize', 8, ...
                 'HorizontalAlignment', ternary(hi < base, 'right', 'left'));
        end
        vline(ax, base, '-', [0 0 0]);
        row_labels = cell(n,1);
        for k = 1:n
            row_labels{k} = sprintf('%s (nominal %g)', SENS.label{k}, SENS.baseline_value(k));
        end
        set(ax, 'YTick', 1:n, 'YTickLabel', flipud(row_labels));
        ylim(ax, [0.4, n + 0.6]);
        span = max(abs([SENS.t_low_s; SENS.t_high_s] - base));
        xlim(ax, base + [-1.6 1.6]*max(span, 0.05));
        labels(ax, 'Pressurant-limited burn [s]', '', ...
               sprintf('Cap-sized study (reference %.2f s): blue = low, gold = high', base));

    case 'sensitivity_h_sweep'
        if isempty(SENS), noData(ax, 'Run the sensitivity study to see this plot.'); return, end
        plot(ax, SENS.h_multipliers, SENS.t_h_sweep_s, 'o-', 'Color', col.lox, ...
             'MarkerFaceColor', col.lox, 'LineWidth', 2);
        set(ax, 'XScale', 'log', 'XTick', SENS.h_multipliers, ...
                'XTickLabel', arrayfun(@(m) sprintf('%gx', m), SENS.h_multipliers, 'UniformOutput', false));
        xlim(ax, [min(SENS.h_multipliers)/1.3, max(SENS.h_multipliers)*1.3]);
        for k = 1:numel(SENS.h_multipliers)
            text(SENS.h_multipliers(k), SENS.t_h_sweep_s(k), sprintf('  %.2f s', SENS.t_h_sweep_s(k)), ...
                 'Parent', ax, 'VerticalAlignment', 'bottom', 'FontSize', 8);
        end
        labels(ax, 'Multiplier on all four ullage h values', 'Pressurant-limited burn [s]', ...
               'Cap-sized study: heat transfer (h)');

    otherwise
        error('FlightVehicle:UnknownPanel', 'Unknown plot panel: %s', panel);
end
hold(ax, 'off');
end

% =========================================================================
% Local helpers
% =========================================================================
function col = colors()
% One color per physical thing, used in every plot.
col.lox       = [0.00 0.45 0.74];   % LOX (blue, as in the heritage stack plot)
col.fuel      = [0.47 0.67 0.19];   % Jet-A (green)
col.n2        = [0.93 0.69 0.13];   % Nitrogen bottle (yellow)
col.reg       = [0.49 0.18 0.56];   % Regulator (purple)
col.limit     = [0.85 0.10 0.10];   % Limits (red)
col.structure = [0.60 0.60 0.60];   % Structure, misc (gray)
col.flight    = [0.10 0.10 0.10];   % Flight curves (black)
end

function labels(ax, x_label, y_label, title_text)
xlabel(ax, x_label);  ylabel(ax, y_label);  title(ax, title_text);
end

function h = hline(ax, y, x_range, style, color)
% Horizontal reference line across x_range.
h = plot(ax, x_range, [y y], style, 'Color', color, 'LineWidth', 1.2);
end

function h = vline(ax, x, style, color)
% Vertical reference line spanning the current y-limits.
y = ylim(ax);
h = plot(ax, [x x], y, style, 'Color', color, 'LineWidth', 1.2);
ylim(ax, y);
end

function limitMarkers(ax, T, B)
% Vertical lines where each limit was crossed in a what-if run, plus the
% design burn. Labels are written at the top of the axes.
items = {B.t_burn_s, 'design burn'; T.limits.droop_s, 'droop limit'; ...
         T.limits.lox_pressure_s, 'LOX below required'; ...
         T.limits.fuel_pressure_s, 'Jet-A below required'; T.limits.bottle_s, 'bottle cannot flow'};
y = ylim(ax);
for k = 1:size(items, 1)
    t = items{k,1};
    if isnan(t) || isinf(t), continue, end
    if k == 1, c = [0 0 0]; else, c = [0.85 0.10 0.10]; end
    plot(ax, [t t], y, ':', 'Color', c, 'LineWidth', 1.2);
    text(t, y(2) - (0.04 + 0.07*(k-1))*diff(y), sprintf(' %s %.2f s', items{k,2}, t), ...
         'Parent', ax, 'Color', c, 'FontSize', 8);
end
ylim(ax, y);
end

function out = noWhatIf(ax, R)
out = isempty(R.T_whatif);
if out, noData(ax, 'What-if run is off (run_past_limit_for_plots = false).'); end
end

function noData(ax, message)
text(0.5, 0.5, message, 'Parent', ax, 'HorizontalAlignment', 'center', 'Units', 'normalized');
set(ax, 'XTick', [], 'YTick', []);
end

function h = polygon(ax, x, y, varargin)
% Filled polygon. XData/YData must be COLUMN vectors: with row vectors,
% patch treats every point as its own one-vertex face and draws nothing.
h = patch('Parent', ax, 'XData', x(:), 'YData', y(:), varargin{:});
end

function out = ternary(condition, a, b)
if condition, out = a; else, out = b; end
end

function drawStack(ax, R, col)
% Vehicle to scale, vertical, bottom at 0. Positions in inches.
S = R.S;  P = R.P;  C = R.C;  in = C.M_TO_IN;
st = S.stack;
r_body = P.d_vehicle_outer_m / 2 * in;
for k = 1:numel(st.section)
    z0 = st.bottom_m(k) * in;  L = st.length_m(k) * in;
    switch st.section{k}
        case 'Engine'
            % Nozzle drawn as a trapezoid (exit at the bottom)
            r_exit = P.d_nozzle_exit_m / 2 * in;  r_top = 0.6 * r_body;
            polygon(ax, [-r_exit r_exit r_top -r_top], [z0 z0 z0+L z0+L], ...
                  'FaceColor', col.structure, 'EdgeColor', 'k');
        case 'LOX tank'
            group = hggroup('Parent', ax, 'Tag', 'LOX tank');
            drawTank(group, z0, S.ox, P.ullage_fraction_ox, col.lox, in);
        case 'Jet-A tank'
            group = hggroup('Parent', ax, 'Tag', 'Jet-A tank');
            drawTank(group, z0, S.fuel, P.ullage_fraction_fuel, col.fuel, in);
        case 'N2 bottle'
            r_b = S.bottle.d_outer_m / 2 * in;
            group = hggroup('Parent', ax, 'Tag', 'N2 bottle');
            drawCapsule(group, z0, L, r_b, col.n2);
        case 'Nose cone'
            polygon(ax, [-r_body r_body 0], [z0 z0 z0+L], ...
                  'FaceColor', [0.85 0.85 0.85], 'EdgeColor', 'k');
        otherwise
            % Bays and gaps: outline of the airframe
            polygon(ax, [-r_body r_body r_body -r_body], [z0 z0 z0+L z0+L], ...
                  'FaceColor', [0.95 0.95 0.95], 'EdgeColor', [0.5 0.5 0.5], 'LineStyle', '--');
    end
    text(r_body*1.4, z0 + L/2, sprintf('%s  %.1f in', st.section{k}, L), 'Parent', ax, ...
         'FontSize', 8, 'VerticalAlignment', 'middle', 'Tag', st.section{k});
end
% Length limit: top of the sections that count toward it
z_limit = P.l_stack_max_m * in;
plot(ax, [-2*r_body 2*r_body], [z_limit z_limit], '--', 'Color', col.limit, 'LineWidth', 1.5);
text(-2*r_body, z_limit, sprintf(' length limit %.0f in (counted: %.1f in)', z_limit, S.l_stack_limited_m*in), ...
     'Parent', ax, 'Color', col.limit, 'VerticalAlignment', 'bottom', 'FontSize', 8);
axis(ax, 'equal');
xlim(ax, [-2.2*r_body, 9*r_body]);
ylim(ax, [-2, max(S.l_vehicle_total_m*in, z_limit) + 4]);
labels(ax, 'Radius [in]', 'Height above engine exit [in]', ...
       sprintf('Vehicle stack, total %.1f in (shaded = liquid at ignition)', S.l_vehicle_total_m*in));
end

function drawTank(ax, z0, Tk, ullage_fraction, color, in)
% Domed tank outline with the liquid at ignition shaded. The liquid fills
% the bottom head first, then the cylinder:
%    level = bottom + head height + (V_liquid - V_heads/2) / A_inner
r = Tk.d_outer_m / 2 * in;  h_cap = Tk.d_outer_m / 4 * in;  L_cyl = Tk.l_cyl_m * in;
[x, z] = capsuleOutline(z0, L_cyl, r, h_cap);
polygon(ax, x, z, 'FaceColor', 'w', 'EdgeColor', 'k', 'LineWidth', 1.2);

v_liquid_m3 = (1 - ullage_fraction) * Tk.v_total_m3;
level = z0 + h_cap + (v_liquid_m3 - Tk.v_heads_m3/2) / Tk.area_inner_m2 * in;
level = min(max(level, z0), z0 + 2*h_cap + L_cyl);
keep = z <= level;
if level <= z0 + h_cap + L_cyl
    % Level in the bottom head or the cylinder: close the shape with a flat surface
    if level >= z0 + h_cap
        r_level = r;
    else
        r_level = r * sqrt(max(0, 1 - ((z0 + h_cap - level) / h_cap)^2));
    end
    xl = [x(keep), r_level, -r_level];  zl = [z(keep), level, level];
else
    % Level in the top head: the kept outline already closes across the level
    xl = x(keep);  zl = z(keep);
end
polygon(ax, xl, zl, 'FaceColor', color, 'EdgeColor', 'none');
polygon(ax, x, z, 'FaceColor', 'none', 'EdgeColor', 'k', 'LineWidth', 1.2);
end

function drawCapsule(ax, z0, L, r, color)
h_cap = min(r, L/2);
[x, z] = capsuleOutline(z0, L - 2*h_cap, r, h_cap);
polygon(ax, x, z, 'FaceColor', color, 'EdgeColor', 'k', 'LineWidth', 1.2);
end

function [x, z] = capsuleOutline(z0, L_cyl, r, h_cap)
% Closed outline: elliptical bottom head, straight cylinder, elliptical top head.
th_b = linspace(pi, 2*pi, 30);  th_t = linspace(0, pi, 30);
x = [r*cos(th_b), r*cos(th_t)];
z = [z0 + h_cap + h_cap*sin(th_b), z0 + h_cap + L_cyl + h_cap*sin(th_t)];
end
