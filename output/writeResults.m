function file_name = writeResults(R, SENS, folder, file_name)
%{
---------------------------------------------------------------------------
writeResults
  Writes the results to a spreadsheet so they can be shared or plotted in
  other tools. One sheet per topic:

    Summary         key numbers (burn, masses, pressures, flight)
    Burn            each limit's longest burn
    FeedBudget      required tank pressure, line by line
    Stack           every section with positions
    Mass            mass budget
    Pressurization  design-burn time histories
    WhatIf          what-if time histories (if run)
    Flight          flight time histories
    Sensitivity     sensitivity results (if run)
    Placeholders    inputs that are still guesses

  MATLAB writes one .xlsx file with writecell (base MATLAB, no toolbox).
  GNU Octave has no writecell, so it writes one .csv file per sheet.

Inputs:  R - runCase result;  SENS - runSensitivity result or [];
         folder - output folder (e.g. 'Outputs')
         file_name - [optional] workbook name to use instead of
                     <vehicle>_<P.writefilename> (used by the UI export)
Output:  file_name - the .xlsx file (or the first .csv file)
---------------------------------------------------------------------------
%}
if nargin < 2, SENS = []; end
if ~exist(folder, 'dir'), mkdir(folder); end
P = R.P;  C = R.C;  psi = C.PA_TO_PSI;  in = C.M_TO_IN;
sheets = struct('name', {}, 'cells', {});

if ~R.ok
    sheets(end+1) = sheet('Summary', {'Result', 'No feasible burn'; 'Reason', R.message});
else
    S = R.S;  T = R.T;  F = R.F;  B = R.B;  sm = T.summary;
    %% Summary
    summary = { ...
        'Quantity', 'Value', 'Unit';
        'Vehicle file', P.vehicle_name, '';
        'Burn duration', B.t_burn_s, 's';
        'Burn set by', B.limiting_constraint, '';
        'Liftoff mass', S.m_total_kg, 'kg';
        'Burnout mass', S.m_final_kg, 'kg';
        'Liftoff TWR', S.twr_ratio, '-';
        'Liftoff thrust', P.f_thrust_n, 'N';
        'Isp at launch site', P.i_sp_s, 's';
        'Ideal delta-V', S.delta_v_ms, 'm/s';
        'Required tank pressure LOX', P.p_tank_required_ox_pa*psi, 'psia';
        'Required tank pressure Jet-A', P.p_tank_required_fuel_pa*psi, 'psia';
        'Regulator lock-up', P.p_regulator_lockup_pa*psi, 'psia';
        'Nitrogen used', sm.m_used_kg, 'kg';
        'Bottle pressure at burnout', sm.p_bottle_end_pa*psi, 'psia';
        'Peak regulator droop', 100*sm.droop_max, '%';
        'Collapse factor LOX', sm.collapse_factor(1), '-';
        'Collapse factor Jet-A', sm.collapse_factor(2), '-';
        'Stack length counted toward limit', S.l_stack_limited_m*in, 'in';
        'Whole vehicle length', S.l_vehicle_total_m*in, 'in';
        'Apogee', F.h_max_m*C.M_TO_FT, 'ft AGL';
        'Tower exit speed', F.v_tower_exit_ms, 'm/s';
        'Max dynamic pressure', F.maxq_pa/1000, 'kPa';
        'Max Mach', F.mach_max, '-'};
    sheets(end+1) = sheet('Summary', summary);

    %% Burn limits
    sheets(end+1) = sheet('Burn', { ...
        'Limit', 'Longest burn [s] (Inf = not reached below cap)';
        'Liftoff TWR', B.t_max_twr_s;  'Stack length', B.t_max_length_s;
        'Pressurant system', B.t_max_gas_s;  'Search cap', B.t_cap_s;
        'Chosen burn', B.t_burn_s;  'Pressurant quick estimate', B.t_gas_estimate_s});

    %% Feed budget
    fb = P.feed_budget;
    sheets(end+1) = sheet('FeedBudget', [{'Term', 'LOX', 'Jet-A'}; fb.term, num2cell(fb.lox_psi), num2cell(fb.fuel_psi)]);

    %% Stack
    st = S.stack;
    sheets(end+1) = sheet('Stack', [{'Section', 'Length [in]', 'Bottom [in]', 'Top [in]', 'Counts toward limit'}; ...
        st.section, num2cell(st.length_m*in), num2cell(st.bottom_m*in), num2cell(st.top_m*in), num2cell(double(st.in_limit))]);

    %% Mass
    names = fieldnames(S.mass);
    sheets(end+1) = sheet('Mass', [{'Item', 'Mass [kg]'}; names, struct2cell(S.mass); ...
        {'Liftoff', S.m_total_kg; 'Burnout', S.m_final_kg}]);

    %% Histories
    sheets(end+1) = sheet('Pressurization', historyCells(T, psi));
    if ~isempty(R.T_whatif)
        sheets(end+1) = sheet('WhatIf', historyCells(R.T_whatif, psi));
    end
    sheets(end+1) = sheet('Flight', [{'t [s]', 'Altitude [m]', 'Velocity [m/s]', 'Acceleration [m/s^2]', ...
        'Thrust [N]', 'Drag [N]', 'Dynamic pressure [Pa]', 'Mach', 'Mass [kg]'}; ...
        num2cell([F.t_s; F.altitude_m; F.velocity_ms; F.acceleration_ms2; F.thrust_n; ...
                  F.drag_n; F.dynamic_pressure_pa; F.mach; F.mass_kg]')]);
end

%% Sensitivity
if ~isempty(SENS)
    rows = [{'Overview design burn [s]', R.B.t_burn_s, '', '', '', ''};
            {'Cap-sized reference [s]', SENS.baseline_s, '', '', '', ''};
            {'Input (model units)', 'Low value', 'Design value', 'High value', 'Cap study at low [s]', 'Cap study at high [s]'};
            SENS.field, num2cell(SENS.low), num2cell(SENS.baseline_value), num2cell(SENS.high), ...
            num2cell(SENS.t_low_s), num2cell(SENS.t_high_s);
            {'h multiplier', 'Cap study burn [s]', 'N2 used [kg]', 'LOX collapse factor', '', ''};
            num2cell(SENS.h_multipliers), num2cell(SENS.t_h_sweep_s), num2cell(SENS.m_used_h_sweep_kg), ...
            num2cell(SENS.cf_lox_h_sweep), repmat({''}, numel(SENS.h_multipliers), 2)];
    sheets(end+1) = sheet('Sensitivity', rows);
end

%% Placeholders
ph = P.placeholder_inputs;
values = cellfun(@(f) valueText(P.(f)), ph(:,1), 'UniformOutput', false);
sheets(end+1) = sheet('Placeholders', [{'Input', 'Value', 'Why it is a placeholder'}; ph(:,1), values, ph(:,2)]);

%% Write
[~, base] = fileparts(P.writefilename);
if exist('OCTAVE_VERSION', 'builtin')
    for k = 1:numel(sheets)
        f = fullfile(folder, sprintf('%s_%s_%s.csv', P.vehicle_name, base, sheets(k).name));
        writeCsv(f, sheets(k).cells);
        if k == 1, file_name = f; end
    end
else
    if nargin < 4 || isempty(file_name)
        file_name = sprintf('%s_%s.xlsx', P.vehicle_name, base);
    end
    file_name = fullfile(folder, file_name);
    if exist(file_name, 'file'), delete(file_name); end
    for k = 1:numel(sheets)
        writecell(sheets(k).cells, file_name, 'Sheet', sheets(k).name);
    end
end
end

% =========================================================================
function s = sheet(name, cells)
s.name = name;  s.cells = cells;
end

function cells = historyCells(T, psi)
header = {'t [s]', 'Bottle p [psia]', 'Bottle T [K]', 'Bottle wall T [K]', 'Bottle N2 [kg]', ...
          'Regulator outlet p [psia]', 'Regulator setting [psia]', 'Droop [%]', 'Regulator outlet T [K]', ...
          'Flow [scfm]', 'Chart flow at 10% droop [scfm]', 'LOX tank p [psia]', 'Jet-A tank p [psia]', ...
          'LOX ullage T [K]', 'Jet-A ullage T [K]', 'LOX ullage N2 [kg]', 'Jet-A ullage N2 [kg]', ...
          'LOX ullage volume [L]', 'Jet-A ullage volume [L]', 'LOX exposed wall T [K]', ...
          'LOX wall heat [W]', 'LOX surface heat [W]', 'Jet-A wall heat [W]', 'Jet-A surface heat [W]'};
data = [T.t_s; T.p_bottle_pa*psi; T.T_bottle_K; T.T_bottle_wall_K; T.m_bottle_kg; ...
        T.p_reg_out_pa*psi; T.p_reg_set_pa*psi; 100*T.droop; T.T_reg_out_K; T.q_scfm; T.q_max10_scfm; ...
        T.p_tank_pa*psi; T.T_ullage_K; T.m_ullage_kg; T.v_ullage_m3*1000; T.T_wall_mean_K(1,:); ...
        T.Q_wall_W(1,:); T.Q_surface_W(1,:); T.Q_wall_W(2,:); T.Q_surface_W(2,:)]';
cells = [header; num2cell(data)];
end

function txt = valueText(v)
if ischar(v), txt = v; else, txt = num2str(v); end
end

function writeCsv(file_name, cells)
% Plain CSV writer (text quoted, numbers with 10 significant digits).
fid = fopen(file_name, 'w');
for i = 1:size(cells, 1)
    for j = 1:size(cells, 2)
        v = cells{i,j};
        if ischar(v)
            fprintf(fid, '"%s"', strrep(v, '"', '""'));
        elseif ~isempty(v)
            fprintf(fid, '%.10g', v);
        end
        if j < size(cells, 2), fprintf(fid, ','); end
    end
    fprintf(fid, '\n');
end
fclose(fid);
end
