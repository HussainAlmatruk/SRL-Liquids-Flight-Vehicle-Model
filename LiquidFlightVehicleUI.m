function fig = LiquidFlightVehicleUI()
%{
---------------------------------------------------------------------------
LiquidFlightVehicleUI
  Interactive front end to the model. Edit inputs on the left, click
  "Run model", and read the results in the tabs on the right. Vehicle
  files are never changed: edits live in this session (Save case keeps
  them in a .mat file).

  FILE RESPONSIBILITIES
    This file            layout, callbacks, tables
    uiInputDefinitions   labels, units, limits of every editable input
    runUIModel           checks the edits and calls model/runCase.m
    output/plotPanel     every plot (the same plots as the main script)

  Nested callbacks share the draft inputs and the last successful result.
  A failed run never replaces the last good result. Needs base MATLAB
  (R2020b or newer for scrollable grid layouts); no toolboxes.
---------------------------------------------------------------------------
%}
model_root = fileparts(mfilename('fullpath'));
addpath(fullfile(model_root, 'UI'), fullfile(model_root, 'model'), fullfile(model_root, 'output'), ...
        fullfile(model_root, 'Vehicles'), fullfile(model_root, 'Regulators'));
C = getConstants();
vehicle_name = 'Scorpion';
draft = viewDefaults(vehicle_name, C);
[D, K] = uiInputDefinitions(draft, C);
result = [];  sens = [];  dirty = true;  busy = false;
input_tables = gobjects(0);  section_buttons = gobjects(0);
section_open = [];  search_open = [];  section_names = {};
setting_controls = {};
navy = [0.08 0.18 0.31];  pale = [0.95 0.97 0.99];
amber = [0.65 0.34 0.04];  red = [0.70 0.12 0.10];

fig = uifigure('Name', 'VAPOR | Liquid Flight Vehicle', 'Position', [40 40 1500 920], 'Tag', 'LFV_UI');
try
    fig.Theme = 'light';
catch
    fig.Color = [1 1 1];
end
fig.CloseRequestFcn = @closeApp;
root = uigridlayout(fig, [3 1]);
root.RowHeight = {52, '1x', 30};  root.ColumnWidth = {'1x'};
root.Padding = [14 10 14 10];  root.BackgroundColor = pale;

%% 1. Header and status line
header = uigridlayout(root, [1 6]);  header.Layout.Row = 1;
header.ColumnWidth = {'1x', 130, 100, 100, 110, 130};  header.Padding = [0 0 0 0];
brand = uigridlayout(header, [2 1]);  brand.RowHeight = {26, 16};
brand.Padding = [0 0 0 0];  brand.RowSpacing = 0;
uilabel(brand, 'Text', 'VAPOR', 'FontSize', 22, 'FontWeight', 'bold', 'FontColor', navy);
uilabel(brand, 'Text', 'CU SRL Liquids - tank sizing, pressurization, mass and flight (preliminary design tool)', 'FontSize', 11);
vehicle_picker = uidropdown(header, 'Items', {'Scorpion', 'Sandbox'}, 'Value', vehicle_name, ...
    'ValueChangedFcn', @changeVehicle, 'Tag', 'vehicle_picker');
load_button   = uibutton(header, 'Text', 'Load case', 'ButtonPushedFcn', @loadCase);
save_button   = uibutton(header, 'Text', 'Save case', 'ButtonPushedFcn', @saveCase);
reset_button  = uibutton(header, 'Text', 'Reset inputs', 'ButtonPushedFcn', @resetInputs);
export_button = uibutton(header, 'Text', 'Export results', 'Enable', 'off', ...
    'ButtonPushedFcn', @exportResults, 'Tag', 'export_results');
status = uilabel(root, 'Text', 'Ready. Edit inputs, then click Run model.', ...
    'FontWeight', 'bold', 'FontColor', navy, 'Tag', 'model_status');
status.Layout.Row = 3;

%% 2. Inputs: model settings (switches and dropdowns), then input tables
body = uipanel(root, 'BorderType', 'none');  body.Layout.Row = 2;
[input_panel, result_panel] = uiSplitPane(body, 'columns', 0.285, [275 410], 'main');
input_panel.Title = 'Inputs';  input_panel.FontWeight = 'bold';  input_panel.ForegroundColor = navy;
input_grid = uigridlayout(input_panel, [5 1]);
input_grid.RowHeight = {28*numel(K) + 12, 30, '1x', 80, 36};
settings_grid = uigridlayout(input_grid, [numel(K) 2]);
settings_grid.ColumnWidth = {200, '1x'};  settings_grid.RowHeight = repmat({22}, 1, numel(K));
settings_grid.Padding = [4 4 4 4];  settings_grid.RowSpacing = 6;
buildSettings();
search_box = uieditfield(input_grid, 'text', 'Placeholder', 'Search inputs by label or variable name', ...
    'ValueChangedFcn', @filterInputs, 'Tag', 'input_search');
sections_grid = uigridlayout(input_grid, [1 1], 'Scrollable', 'on');
sections_grid.Padding = [0 0 0 0];  sections_grid.RowSpacing = 4;
help_text = uitextarea(input_grid, 'Editable', 'off', ...
    'Value', {'Select a row to see its variable name and purpose.'; 'Values use the units shown.'});
run_button = uibutton(input_grid, 'Text', 'Run model', 'FontWeight', 'bold', ...
    'BackgroundColor', navy, 'FontColor', [1 1 1], 'ButtonPushedFcn', @runNow, 'Tag', 'run_model');

%% 3. Result tabs. Axes are created once and redrawn after each run.
tabs_grid = uigridlayout(result_panel, [1 1], 'Padding', [0 0 0 0]);
tabs = uitabgroup(tabs_grid, 'Tag', 'result_tabs');

% --- Overview ---
overview = uitab(tabs, 'Title', 'Overview');
ov_grid = uigridlayout(overview, [2 1]);  ov_grid.RowHeight = {164, '1x'};
card_host = uipanel(ov_grid, 'BorderType', 'none', 'AutoResizeChildren', 'off');
cards_grid = uigridlayout(card_host, [2 4], 'Scrollable', 'on', 'Padding', [0 0 0 0], ...
    'ColumnSpacing', 6, 'RowSpacing', 6, 'RowHeight', {78,78});
card_titles = {'Design burn','Liftoff wet mass','Dry hardware mass','Burnout mass', ...
               'Vehicle length','Liftoff thrust / weight','Estimated apogee','Loaded propellant'};
cards = gobjects(1,8);  card_sub = gobjects(1,8);  tiles = gobjects(1,8);
ice = [0.91 0.94 0.97]; sage = [0.90 0.95 0.93]; sand = [0.97 0.94 0.88];
backgrounds = {ice,sage,sage,sage,ice,ice,ice,sand};
for i = 1:numel(card_titles)
    tiles(i) = uipanel(cards_grid, 'BorderType', 'none', 'BackgroundColor', backgrounds{i});
    cg = uigridlayout(tiles(i), [3 1], 'RowHeight', {16,23,'1x'}, 'RowSpacing', 1, ...
        'Padding', [8 3 8 3], 'BackgroundColor', backgrounds{i});
    uilabel(cg, 'Text', card_titles{i}, 'FontColor', navy);
    cards(i) = uilabel(cg, 'Text', '—', 'FontSize', 19, 'FontWeight', 'bold', ...
        'FontColor', navy, 'Tag', sprintf('overview_card_%d', i));
    card_sub(i) = uilabel(cg, 'Text', '', 'FontSize', 11, 'FontColor', navy, 'WordWrap', 'on');
end
card_host.SizeChangedFcn = @(~,~) arrangeCards();
arrangeCards();
ov_body = uipanel(ov_grid, 'BorderType', 'none');
[ov_charts, ov_info] = uiSplitPane(ov_body, 'rows', 0.67, [105 75], 'overview');
ov_refresh = uiPlotGrid(ov_charts, {'Burn limits','Mass breakdown','Tank pressures','Nitrogen mass','Altitude','Velocity'}, ...
    {'burn_limits','mass_breakdown','tank_pressure','nitrogen_mass','altitude','velocity'}, ...
    'overview', @drawPanel);
ov_info_grid = uigridlayout(ov_info, [1 1], 'Padding', [0 0 0 0]);
ov_bottom = uitabgroup(ov_info_grid);
checks_tab = uitab(ov_bottom, 'Title', 'Checks');
checks_grid = uigridlayout(checks_tab, [1 2], 'ColumnWidth', {'3x','2x'});
check_table = plainTable(checks_grid);  check_table.Tag = 'model_checks';
check_table.ColumnName = {'Model check', 'Actual', 'Limit', 'Status'};
check_table.ColumnWidth = {'auto','auto','auto','auto'};
summary_tab = uitab(ov_bottom, 'Title', 'Summary');
summary_grid = uigridlayout(summary_tab, [1 1]);
summary_table = plainTable(summary_grid);  summary_table.Tag = 'overview_values';
warning_area = uitextarea(checks_grid, 'Editable', 'off', 'Value', {'Run the model to see warnings here.'});

% --- Select a plot here, or open several independent windows from Plots. ---
press_tab = uitab(tabs, 'Title', 'Pressurization');
press_panels = {'tank_pressure', 'droop', 'bottle_pressure', 'flow', 'temperatures', 'nitrogen_mass', 'heat'};
press_names = {'Tank pressures', 'Regulator droop', 'Bottle pressure', 'Regulator flow', ...
               'Temperatures', 'Nitrogen inventory', 'Ullage heat transfer'};
[press_refresh, press_table] = plotPage(press_tab, press_names, press_panels, 'press');
press_table.Tag = 'pressurization_summary';

% --- Vehicle ---
vehicle_tab = uitab(tabs, 'Title', 'Vehicle');
[veh_plot, veh_details] = uiSplitPane(vehicle_tab, 'columns', 0.53, [160 180], 'vehicle');
veh_axes_grid = uigridlayout(veh_plot, [1 1]); ax.stack = uiaxes(veh_axes_grid);
veh_right = uigridlayout(veh_details, [3 1]);  veh_right.RowHeight = {'1x', 30, '1x'};
stack_table = plainTable(veh_right);  stack_table.Tag = 'stack_table';
tank_picker = uidropdown(veh_right, 'Items', {'LOX tank','Jet-A tank','N2 bottle'}, ...
    'Tag', 'tank_picker', 'ValueChangedFcn', @(~,~) showTank());
tank_table  = plainTable(veh_right);  tank_table.Tag = 'tank_table';

% --- Flight ---
flight_tab = uitab(tabs, 'Title', 'Flight');
flight_panels = {'altitude', 'velocity', 'acceleration', 'dynamic_pressure', 'mach'};
flight_names = {'Altitude', 'Velocity', 'Acceleration', 'Dynamic pressure', 'Mach'};
[flight_refresh, flight_table] = plotPage(flight_tab, flight_names, flight_panels, 'flight');
flight_table.Tag = 'flight_summary';

% --- Component inventory carried in the saved case ---
mass_tab = uitab(tabs, 'Title', 'Mass');
inventory = uiMassInventory(mass_tab, C);
inventories = struct();

% --- Sensitivity ---
sens_tab = uitab(tabs, 'Title', 'Sensitivity');
sens_grid = uigridlayout(sens_tab, [3 1], 'RowHeight', {32,40,'1x'});
sens_top = uigridlayout(sens_grid, [1 2], 'ColumnWidth', {'1x',150}, 'Padding', [0 0 0 0]);
sens_reference = uilabel(sens_top, 'Text', 'Run the model to see the design and comparison inputs.', ...
    'Tag', 'design_reference', 'FontWeight', 'bold', 'WordWrap', 'on');
sens_button = uibutton(sens_top, 'Text', 'Run cap-sized study', 'Enable', 'off', ...
    'ButtonPushedFcn', @runSensitivityNow, 'Tag', 'run_sensitivity');
uilabel(sens_grid, 'WordWrap', 'on', 'Text', ['The comparison sizes propellant tanks for the longest burn allowed in the search. ' ...
    'Blue uses the low setting and gold the high setting. Blank Low and High cells mean the input changes only in the combined sweep.']);
sens_body = uipanel(sens_grid, 'BorderType', 'none');
[input_pane, chart_pane] = uiSplitPane(sens_body, 'rows', 0.31, [85 130], 'sensitivity');
design_grid = uigridlayout(input_pane, [1 1], 'Padding', [2 2 2 2]);
sens_table = plainTable(design_grid);  sens_table.Tag = 'sensitivity_inputs';
sens_table.ColumnName = {'Input','Unit','Low','Design value','High'};
sens_table.ColumnWidth = {'auto','auto','auto','auto','auto'};
sens_refresh = uiPlotGrid(chart_pane, {'One input at a time','Combined heat transfer'}, ...
    {'sensitivity_tornado','sensitivity_h_sweep'}, 'sensitivity', @drawPanel);

plot_menu = uimenu(fig, 'Text', 'Plots');
plot_ids = [{'burn_limits','mass_breakdown','stack'}, press_panels, flight_panels, ...
            {'sensitivity_tornado','sensitivity_h_sweep'}];
plot_names = [{'Burn limits','Mass breakdown','Vehicle stack'}, press_names, flight_names, ...
              {'Cap study by input','Cap study coefficient sweep'}];
for i = 1:numel(plot_ids)
    uimenu(plot_menu, 'Text', plot_names{i}, 'MenuSelectedFcn', @(~,~) openPlot(plot_ids{i}));
end

% --- Data and log ---
data_tab = uitab(tabs, 'Title', 'Data & log');
[data_top, log_panel] = uiSplitPane(data_tab, 'rows', 0.78, [105 45], 'data');
data_grid = uigridlayout(data_top, [2 1]);  data_grid.RowHeight = {32, '1x'};
log_grid = uigridlayout(log_panel, [1 1]);
data_picker = uidropdown(data_grid, 'Items', {'Summary', 'Burn solution', 'Feed pressure budget', ...
    'Stack', 'Mass', 'Pressurization history', 'Flight history', ...
    'Placeholder inputs', 'All inputs', 'Constants'}, 'ValueChangedFcn', @(~,~) showData(), 'Tag', 'data_picker');
data_table = plainTable(data_grid);  data_table.Tag = 'all_data';
log_area = uitextarea(log_grid, 'Editable', 'off', 'FontName', 'Monospaced', ...
    'Value', {'Run messages and errors appear here.'}, 'Tag', 'run_log');

buildInputSections();  showInputs();
fig.UserData = struct('result', result, 'dirty', dirty);

%% 4. Input callbacks
    function buildSettings()
        % One row per model setting: a switch for true/false, a dropdown for choices.
        delete(settings_grid.Children);
        setting_controls = cell(1, numel(K));
        for j = 1:numel(K)
            k = K(j);
            lbl = uilabel(settings_grid, 'Text', k.label, 'Tooltip', k.note);
            lbl.Layout.Row = j;  lbl.Layout.Column = 1;
            if strcmp(k.kind, 'switch')
                control = uiswitch(settings_grid, 'slider', 'Items', {'Off', 'On'}, ...
                    'Value', onOff(draft.(k.field)), 'Tooltip', k.note, ...
                    'ValueChangedFcn', @(src, ~) editSetting(k.field, strcmp(src.Value, 'On')));
            else
                choices = k.choices;
                if ~ismember(draft.(k.field), choices), choices{end+1} = draft.(k.field); end
                control = uidropdown(settings_grid, 'Items', choices, 'Value', draft.(k.field), ...
                    'Tooltip', k.note, 'ValueChangedFcn', @(src, ~) editSetting(k.field, src.Value));
            end
            control.Layout.Row = j;  control.Layout.Column = 2;
            setting_controls{j} = control;
        end
    end

    function editSetting(field, value)
        draft.(field) = value;
        k = K(strcmp({K.field}, field));
        help_text.Value = {field; k.note};
        markDirty();
    end

    function buildInputSections()
        % One button and table per group. Closing a section gives its space back.
        delete(sections_grid.Children);
        order = {'Burn and limits', 'Feed pressure budget', 'Regulator', 'Heat transfer', ...
                 'Pre-press start state', 'Propellants', 'Nitrogen', 'Nitrogen bottle', ...
                 'Geometry and stack', 'Tank construction', 'Vehicle mass', 'Engine', 'Flight and numerics'};
        available = unique({D.group}, 'stable');
        section_names = [order(ismember(order, available)), available(~ismember(available, order))];
        section_names{end+1} = 'Physical constants';
        section_open = ismember(section_names, {'Burn and limits', 'Heat transfer'});
        search_open = true(size(section_open));
        input_tables = gobjects(1, numel(section_names));
        section_buttons = gobjects(1, numel(section_names));
        heights = cell(1, numel(section_names));
        for j = 1:numel(section_names)
            name = section_names{j};
            heights{j} = 34;
            sg = uigridlayout(sections_grid, [2 1]);  sg.Layout.Row = j;
            sg.Padding = [0 0 0 0];  sg.RowSpacing = 0;  sg.RowHeight = {34, 0};
            section_buttons(j) = uibutton(sg, 'HorizontalAlignment', 'left', 'FontWeight', 'bold', ...
                'ButtonPushedFcn', @(~,~) toggleSection(j), 'Tag', ['section_' strrep(name, ' ', '_')]);
            input_tables(j) = uitable(sg, 'ColumnName', {'Input', 'Value', 'Unit'}, ...
                'ColumnEditable', [false true false], 'ColumnWidth', {200, 92, 92}, 'RowName', {}, ...
                'CellEditCallback', @editInput, 'CellSelectionCallback', @describeInput, 'Tag', 'input_table');
            if strcmp(name, 'Physical constants')
                input_tables(j).ColumnEditable = false;
                input_tables(j).ColumnName = {'Constant (units in name)', 'Value'};
                input_tables(j).ColumnWidth = {260, 'auto'};
                input_tables(j).CellSelectionCallback = [];
                input_tables(j).CellEditCallback = [];
            end
        end
        sections_grid.RowHeight = heights;
    end

    function toggleSection(index)
        if isempty(strtrim(search_box.Value))
            section_open(index) = ~section_open(index);
        else
            search_open(index) = ~search_open(index);
        end
        showInputs();
    end

    function filterInputs(~, ~)
        search_open = true(size(section_open));
        showInputs();
    end

    function showInputs()
        query = lower(strtrim(search_box.Value));
        for s = 1:numel(section_names)
            name = section_names{s};  tbl = input_tables(s);
            if strcmp(name, 'Physical constants')
                constants = structRows(C);
                keep = cellfun(@(x) isempty(query) || ~isempty(strfind(lower(x), query)), constants(:,1));
                tbl.Data = constants(keep, :);
                count = sum(keep);
            else
                in_group = find(strcmp({D.group}, name));
                match = cellfun(@(f, l) isempty(query) || ~isempty(strfind(lower(f), query)) || ...
                                        ~isempty(strfind(lower(l), query)), {D(in_group).field}, {D(in_group).label});
                indices = in_group(match);
                tbl.UserData = indices;      % Row -> catalogue index, so a filtered edit hits the right field
                count = numel(indices);  rows = cell(count, 3);
                for j = 1:count
                    d = D(indices(j));  value = draft.(d.field);
                    if strcmp(d.field, 't_burn_s') && draft.solve_burn_time && dirty
                        text_value = 'Run to solve';
                    elseif ischar(value)
                        text_value = value;
                    else
                        text_value = sprintf('%.10g', (value + uiPressureOffset(d.field, draft)) / d.scale);
                    end
                    rows(j, :) = {d.label, text_value, d.unit};
                end
                tbl.Data = rows;
            end
            expanded = section_open(s);
            if ~isempty(query), expanded = search_open(s) && count > 0; end
            table_height = 0;  symbol = '+';  tbl.Visible = 'off';
            if expanded && count > 0
                table_height = 27 + 25*count;  symbol = '-';  tbl.Visible = 'on';
            end
            section_buttons(s).Text = sprintf('[%s] %s (%d)', symbol, name, count);
            tbl.Parent.RowHeight = {34, table_height};
            sections_grid.RowHeight{s} = 34 + table_height;
            tbl.Parent.Visible = 'on';
            if ~isempty(query) && count == 0
                tbl.Parent.Visible = 'off';
                sections_grid.RowHeight{s} = 0;
            end
        end
    end

    function describeInput(source, event)
        if isempty(event.Indices) || isempty(source.UserData), return; end
        d = D(source.UserData(event.Indices(1)));
        help_text.Value = {d.field; d.note; ['Display unit: ' d.unit]};
    end

    function editInput(source, event)
        d = D(source.UserData(event.Indices(1)));
        try
            if strcmp(d.field, 't_burn_s') && draft.solve_burn_time
                error('Burn duration is calculated. Switch "Solve burn time" off to type one.');
            end
            raw = strtrim(char(string(event.NewData)));
            if ischar(draft.(d.field))
                value = raw;
            elseif strcmpi(raw, 'nan')
                value = NaN;
            else
                number = str2double(raw);
                assert(~isnan(number), 'Enter a number for %s.', d.label);
                value = number * d.scale - uiPressureOffset(d.field, draft);
            end
            uiInputDefinitions(draft, C, struct(d.field, value));   % Same check as a run
            draft.(d.field) = value;
            markDirty();
        catch ME
            help_text.Value = {d.field; ME.message};
            help_text.FontColor = red;
        end
        showInputs();
    end

    function markDirty()
        dirty = true;  export_button.Enable = 'off';  sens_button.Enable = 'off';
        help_text.FontColor = [0 0 0];
        status.Text = 'Inputs changed. Run the model again; the results shown are from the last run.';
        status.FontColor = amber;
        fig.UserData = struct('result', result, 'dirty', dirty);
        showCheckRows({'Inputs changed', '', '', 'Pending'});
        warning_area.Value = {'Run the model to refresh the checks and warnings.'};
        showInputs();
    end

    function changeVehicle(~, ~)
        inventories.(vehicle_name) = inventory.table.Data;
        vehicle_name = vehicle_picker.Value;
        if isfield(inventories, vehicle_name)
            inventory.setRows(inventories.(vehicle_name));
        else
            inventory.setRows(cell(0,5));
        end
        resetInputs();
    end

    function resetInputs(~, ~)
        draft = viewDefaults(vehicle_name, C);  [D, K] = uiInputDefinitions(draft, C);
        search_box.Value = '';  buildSettings();  buildInputSections();  markDirty();
    end

    function edits = snapshotInputs()
        % Every editable value (not just the changes), so a saved case is complete.
        edits = struct('run_past_limit_for_plots', false);
        for j = 1:numel(D), edits.(D(j).field) = draft.(D(j).field); end
        for j = 1:numel(K), edits.(K(j).field) = draft.(K(j).field); end
    end

    function saveCase(~, ~)
        [file, folder] = uiputfile('*.mat', 'Save input case', [vehicle_name '_case.mat']);
        if isequal(file, 0), return; end
        input_case = struct('vehicle_name', vehicle_name, 'inputs', snapshotInputs(), ...
                            'mass_inventory', {inventory.table.Data}); %#ok<NASGU>
        save(fullfile(folder, file), 'input_case');
        status.Text = ['Input case saved: ' file];
    end

    function loadCase(~, ~)
        [file, folder] = uigetfile('*.mat', 'Load input case');
        if isequal(file, 0), return; end
        try
            loaded = load(fullfile(folder, file), 'input_case');
            input_case = loaded.input_case;
            assert(ismember(input_case.vehicle_name, {'Scorpion', 'Sandbox'}), 'Unknown vehicle in the case file.');
            candidate = viewDefaults(input_case.vehicle_name, C);
            uiInputDefinitions(candidate, C, input_case.inputs);    % Validate before changing anything
            names = fieldnames(input_case.inputs);
            for j = 1:numel(names), candidate.(names{j}) = input_case.inputs.(names{j}); end
            rows = cell(0,5);
            if isfield(input_case, 'mass_inventory')
                rows = validateMassInventory(input_case.mass_inventory);
            end
            inventories.(vehicle_name) = inventory.table.Data;
            inventory.setRows(rows);
            vehicle_name = input_case.vehicle_name;  vehicle_picker.Value = vehicle_name;
            draft = candidate;  [D, K] = uiInputDefinitions(draft, C);
            search_box.Value = '';  buildSettings();  buildInputSections();  markDirty();
            help_text.Value = {'Case loaded. Click Run model to calculate.'};
        catch ME
            uialert(fig, ME.message, 'Could not load case');
        end
    end

%% 5. Run and render. A failed run keeps the last good result on screen.
    function runNow(~, ~)
        if busy, return; end
        busy = true;  setControls('off');
        try
            next = runUIModel(vehicle_name, snapshotInputs(), @showProgress);
            log_area.Value = next.log;
            if ~next.ok
                dirty = true;
                showCheckRows({'Latest attempt', '', '', 'Fail'});
                status.Text = ['No feasible burn: ' next.message];  status.FontColor = red;
                warning_area.Value = {['No feasible burn: ' next.message]};
            else
                result = next;  sens = [];  dirty = false;
                draft.t_burn_s = result.B.t_burn_s;
                renderResults();
                status.Text = sprintf('%s | completed %s | burn %.2f s, set by %s | run time %.1f s', ...
                    result.P.vehicle_name, result.completed_at, result.B.t_burn_s, ...
                    result.B.limiting_constraint, result.run_time_s);
                status.FontColor = navy;
            end
        catch ME
            dirty = true;
            showCheckRows({'Latest attempt', '', '', 'Unknown'});
            status.Text = ['Run failed: ' ME.message];  status.FontColor = red;
            warning_area.Value = {ME.message};
            log_area.Value = splitlines(string(getReport(ME, 'basic', 'hyperlinks', 'off')));
        end
        fig.UserData = struct('result', result, 'dirty', dirty);
        showInputs();
        finishRun();
    end

    function runSensitivityNow(~, ~)
        if busy || isempty(result) || dirty, return; end
        busy = true;  setControls('off');
        try
            sens = runSensitivity(result, @showProgress);
            sens_refresh();
            status.Text = sprintf('Design %.2f s  |  Cap-sized comparison %.2f s', result.B.t_burn_s, sens.baseline_s);
            status.FontColor = navy;
        catch ME
            status.Text = ['Sensitivity failed: ' ME.message];  status.FontColor = red;
        end
        finishRun();
    end

    function showProgress(message)
        status.Text = message;  status.FontColor = navy;  drawnow;
    end

    function finishRun()
        if ~isvalid(fig), return; end
        busy = false;  setControls('on');
        % Export and sensitivity need a result that matches the inputs on screen
        if ~isempty(result) && ~dirty
            export_button.Enable = 'on';  sens_button.Enable = 'on';
        else
            export_button.Enable = 'off'; sens_button.Enable = 'off';
        end
    end

    function setControls(enabled)
        controls = [{vehicle_picker, load_button, save_button, reset_button, search_box, run_button, sens_button}, ...
                    num2cell(input_tables), num2cell(section_buttons), setting_controls];
        for j = 1:numel(controls)
            if isvalid(controls{j}), controls{j}.Enable = enabled; end
        end
        export_button.Enable = 'off';
    end

    function renderResults()
        R = result;  P = R.P;  S = R.S;  F = R.F;  B = R.B;  T = R.T;
        in = C.M_TO_IN;  psi = C.PA_TO_PSI;
        % --- Cards ---
        cards(1).Text = sprintf('%.2f s', B.t_burn_s);
        card_sub(1).Text = B.limiting_constraint;
        if startsWith(B.limiting_constraint,'Pressurant system') && ~isempty(B.gas_limit_reason)
            card_sub(1).Text = ['Next longer trial · ' B.gas_limit_reason];
        end
        hardware_kg = S.mass.lox_tank_kg + S.mass.fuel_tank_kg + S.mass.n2_bottle_kg + ...
                      S.mass.misc_plumbing_kg + S.mass.added_kg;
        masses = [S.m_total_kg, hardware_kg, S.m_final_kg];
        for j = 1:3
            cards(j+1).Text = sprintf('%.2f kg', masses(j));
            card_sub(j+1).Text = sprintf('%.1f lb', masses(j)*C.KG_TO_LBM);
        end
        card_sub(3).Text = [card_sub(3).Text ' · hardware only'];
        card_sub(4).Text = [card_sub(4).Text ' · includes residual fluids'];
        cards(5).Text = sprintf('%.2f m', S.l_vehicle_total_m);
        card_sub(5).Text = sprintf('Counted stack %.2f m', S.l_stack_limited_m);
        cards(6).Text = sprintf('%.2f', S.twr_ratio);
        card_sub(6).Text = sprintf('Minimum %.2f', P.twr_minimum_ratio);
        cards(7).Text = sprintf('%.0f m', F.h_max_m);
        card_sub(7).Text = sprintf('%.0f ft AGL · placeholder aero', F.h_max_m*C.M_TO_FT);
        cards(8).Text = sprintf('%.2f kg', S.m_ox_kg + S.m_fuel_kg);
        card_sub(8).Text = sprintf('LOX %.2f · Jet-A %.2f kg', S.m_ox_kg, S.m_fuel_kg);
        if P.solve_burn_time
            burn_detail = sprintf('%.6f s (search resolution %.3g s)', B.t_burn_s, P.burn_time_tolerance_s);
        else
            burn_detail = sprintf('%.6f s (entered duration)', B.t_burn_s);
        end
        cards(1).Tooltip = burn_detail;
        % --- Overview tables ---
        sm = T.summary;
        summary_table.Data = { ...
            'Design burn', burn_detail;
            'Pre-press source', P.prepress_source;
            'Liftoff thrust', sprintf('%.0f N (%.0f lbf)', P.f_thrust_n, P.f_thrust_n*C.N_TO_LBF);
            'Isp at launch site', sprintf('%.1f s', P.i_sp_s);
            'Prescribed propellant flow', sprintf('%.3g kg/s (fixed throughout burn)', P.m_dot_total_kgs);
            'Required tank pressure LOX / Jet-A', sprintf('%.1f / %.1f psia', P.p_tank_required_ox_pa*psi, P.p_tank_required_fuel_pa*psi);
            'Regulator lock-up', sprintf('%.1f psia', P.p_regulator_lockup_pa*psi);
            'Nitrogen used from bottle', sprintf('%.3f kg of %.3f kg', sm.m_used_kg, sm.m_bottle_start_kg);
            'Bottle at burnout', sprintf('%.0f psia, %.0f K', sm.p_bottle_end_pa*psi, sm.T_bottle_end_K);
            'Collapse factor LOX / Jet-A', sprintf('%.3f / %.3f', sm.collapse_factor(1), sm.collapse_factor(2));
            'Peak droop', sprintf('%.2f %%', 100*sm.droop_max);
            'LOX / Jet-A loaded', sprintf('%.2f / %.2f kg', S.m_ox_kg, S.m_fuel_kg);
            'Ideal delta-V', sprintf('%.0f m/s', S.delta_v_ms);
            'Tower exit speed', sprintf('%.1f m/s', F.v_tower_exit_ms)};
        summary_table.ColumnName = {'Quantity', 'Value'};
        summary_table.ColumnWidth = {230, 'auto'};
        showCheckRows(uiModelChecks(R));
        if isempty(R.warnings)
            warning_area.Value = {'No warnings.'; ''; 'Placeholder inputs still in use:'; ...
                                  strjoin(P.placeholder_inputs(:,1)', ', ')};
        else
            warning_area.Value = [{'WARNINGS'}; strcat({'- '}, R.warnings(:)); {''; 'Placeholder inputs still in use:'}; ...
                                  {strjoin(P.placeholder_inputs(:,1)', ', ')}];
        end

        % --- Plots (every plot is drawn by output/plotPanel.m) ---
        ov_refresh();  press_refresh();  flight_refresh();  sens_refresh();
        sens_reference.Text = sprintf('Overview burn %.2f s   |   Comparison tanks sized for %.2f s', ...
            B.t_burn_s, P.t_burn_max_s);
        sens_table.Data = sensitivityInputs(P, D);
        plotPanel(ax.stack, 'stack', R);

        % --- Pressurization summary ---
        press_table.Data = { ...
            'Burn simulated', sprintf('%.2f s, step %.3f s', T.t_s(end), T.dt_s);
            'Fill', sprintf('%.1f psia, %.1f K, %.3f kg', P.p_storage_pressurant_pa*psi, P.pressurant_fill_temp_k, S.n2.m_bottle_fill_kg);
            'N2 for pre-press (before ignition)', sprintf('%.3f kg from %s', S.n2.m_prepress_kg, P.prepress_source);
            'N2 from bottle during burn', sprintf('%.3f kg', sm.m_used_kg);
            'N2 supplied to LOX / Jet-A during burn', sprintf('%.3f kg / %.3f kg', sm.m_supplied_kg(1), sm.m_supplied_kg(2));
            'Coldest regulator outlet', sprintf('%.1f K', sm.T_reg_out_min_K);
            'LOX liquid input / initial gas above LOX', sprintf('%.2f K / %.1f K', P.ox_temp_k, P.T_ullage_start_ox_k);
            'Ullage gas at burnout', sprintf('%.0f K LOX, %.0f K Jet-A', T.T_ullage_K(1,end), T.T_ullage_K(2,end));
            'Tank pressure at droop limit', sprintf('%.1f psia', P.p_tank_at_droop_limit_pa*psi);
            'Energy / mass check', sprintf('%.1e / %.1e kg', sm.energy_error_frac, sm.mass_error_kg);
            'Nitrogen model', P.gas_model;  'Regulator', sprintf('%s (%s)', P.regulator.name, P.regulator_model)};
        press_table.ColumnName = {'Pressurization', 'Value'};
        press_table.ColumnWidth = {200, 'auto'};

        % --- Vehicle tables ---
        st = S.stack;  rows = cell(numel(st.section), 4);
        for j = 1:numel(st.section)
            rows(j, :) = {st.section{j}, sprintf('%.2f', st.length_m(j)*in), ...
                          sprintf('%.1f - %.1f', st.bottom_m(j)*in, st.top_m(j)*in), yesNo(st.in_limit(j))};
        end
        stack_table.Data = rows;
        stack_table.ColumnName = {'Section', 'Length [in]', 'Position [in]', 'In limit'};
        stack_table.ColumnWidth = {120, 90, 120, 'auto'};
        for j = 1:numel(tank_picker.Items)
            name = tank_picker.Items{j};
            targets = findall(ax.stack, 'Tag', name);
            for k = 1:numel(targets)
                set(findall(targets(k)), 'ButtonDownFcn', @(~,~) selectTank(name));
            end
        end
        showTank();

        % --- Flight table ---
        flight_table.Data = { ...
            'Apogee', sprintf('%.0f ft AGL (%.0f m) at %.1f s', F.h_max_m*C.M_TO_FT, F.h_max_m, F.t_apogee_s);
            'Burnout speed', sprintf('%.0f m/s', F.v_burnout_ms);
            'Max Mach', sprintf('%.2f', F.mach_max);
            'Max dynamic pressure', sprintf('%.1f kPa (%.1f psi)', F.maxq_pa/1000, F.maxq_pa*psi);
            'Max drag', sprintf('%.0f N', F.f_drag_max_n);
            'Max acceleration', sprintf('%.1f g', F.a_max_ms2/C.g_earth_ms2);
            'Tower exit', sprintf('%.1f m/s at %.2f s', F.v_tower_exit_ms, F.t_tower_exit_s);
            'Launch altitude (ISA)', sprintf('%.0f m', F.h_launch_asl_m);
            'Not modeled', 'wind, tilt, thrust ramps, parachutes'};
        flight_table.ColumnName = {'Flight', 'Value'};
        flight_table.ColumnWidth = {170, 'auto'};
        showData();
    end

    function showCheckRows(rows)
        removeStyle(check_table);
        check_table.Data = rows;
        pass = find(strcmp(rows(:,4), 'Pass'));
        fail = find(strcmp(rows(:,4), 'Fail'));
        if ~isempty(pass), addStyle(check_table, uistyle('FontColor', [0.05 0.43 0.18]), 'row', pass); end
        if ~isempty(fail), addStyle(check_table, uistyle('FontColor', red), 'row', fail); end
    end

    function arrangeCards()
        columns = max(1, min(4, floor(card_host.Position(3)/151)));
        for k = 1:numel(tiles)
            tiles(k).Layout.Row = ceil(k/columns);
            tiles(k).Layout.Column = mod(k-1, columns)+1;
        end
        cards_grid.ColumnWidth = repmat({'1x'}, 1, columns);
        cards_grid.RowHeight = repmat({78}, 1, ceil(numel(tiles)/columns));
    end

    function [refresh, tbl] = plotPage(parent, labels, panels, prefix)
        [charts, details] = uiSplitPane(parent, 'rows', 0.72, [125 80], prefix);
        refresh = uiPlotGrid(charts, labels, panels, prefix, @drawPanel);
        table_grid = uigridlayout(details, [1 1], 'Padding', [4 2 4 2]);
        tbl = plainTable(table_grid);
    end

    function drawPanel(axes_handle, panel)
        if isempty(result)
            title(axes_handle, strrep(panel,'_',' '));
            return
        end
        plotPanel(axes_handle, panel, result, sens);
    end

    function openPlot(panel)
        if isempty(result)
            status.Text = 'Run a case before opening a plot.';
            return
        end
        window = uifigure('Name', sprintf('VAPOR | %s | %s', result.P.vehicle_name, result.completed_at), ...
                          'Position', [100 100 830 540], 'Tag', 'vapor_plot');
        grid = uigridlayout(window, [1 1]);
        plotPanel(uiaxes(grid), panel, result, sens);
    end

    function selectTank(name)
        tank_picker.Value = name;
        showTank();
    end

    function showTank()
        if isempty(result), return; end
        S = result.S;
        switch tank_picker.Value
            case 'LOX tank'
                tank = S.ox;
            case 'Jet-A tank'
                tank = S.fuel;
            otherwise
                tank = S.bottle;
        end
        % Display quantities returned by the model. Bottle specs have fewer fields.
        specs = {'v_total_m3','Capacity [L]',1000; 'v_internal_m3','Capacity [L]',1000;
                 'v_heads_m3','Both heads, internal volume [L]',1000;
                 'l_cyl_m','Cylinder length [in]',C.M_TO_IN; 'l_total_m','Total length [in]',C.M_TO_IN;
                 'd_outer_m','Outside diameter [in]',C.M_TO_IN; 'd_inner_m','Inside diameter [in]',C.M_TO_IN;
                 't_wall_m','Wall [in]',C.M_TO_IN;
                 'm_empty_kg','Empty mass [kg]',1; 'm_empty_calculated_kg','Calculated shell mass [kg]',1};
        rows = cell(0,2);
        for j = 1:size(specs,1)
            field = specs{j,1};
            if isfield(tank, field)
                rows(end+1,:) = {specs{j,2}, sprintf('%.4g', tank.(field) * specs{j,3})};
            end
        end
        if isfield(tank, 'v_heads_m3')
            rows(end+1,:) = {'Cylinder, internal volume [L]', sprintf('%.4g', 1000*(tank.v_total_m3 - tank.v_heads_m3))};
            rows(end+1,:) = {'One head, axial length [in]', sprintf('%.4g', (tank.l_total_m - tank.l_cyl_m)*C.M_TO_IN/2)};
        end
        if isfield(tank, 'mass_source'), rows(end+1,:) = {'Mass source',tank.mass_source}; end
        tank_table.Data = rows; tank_table.ColumnName = {'Specification',tank_picker.Value};
        tank_table.ColumnWidth = {'auto','auto'};
    end

    function showData()
        if isempty(result), return; end
        R = result;  psi = C.PA_TO_PSI;
        switch data_picker.Value
            case 'Summary'
                data = summary_table.Data;  columns = {'Quantity', 'Value'};
            case 'Burn solution'
                data = structRows(R.B);  columns = {'Field', 'Value'};
            case 'Feed pressure budget'
                fb = R.P.feed_budget;
                data = [fb.term, num2cell(fb.lox_psi), num2cell(fb.fuel_psi)];  columns = {'Term', 'LOX', 'Jet-A'};
            case 'Stack'
                data = stack_table.Data;  columns = stack_table.ColumnName;
            case 'Mass'
                data = [fieldnames(R.S.mass), struct2cell(R.S.mass)];  columns = {'Item', 'kg'};
            case 'Pressurization history'
                [data, columns] = historyRows(R.T, psi);
            case 'Flight history'
                F = R.F;
                data = num2cell([F.t_s; F.altitude_m; F.velocity_ms; F.acceleration_ms2; F.thrust_n; F.drag_n; F.mach]');
                columns = {'t [s]', 'Altitude [m]', 'Velocity [m/s]', 'Accel [m/s^2]', 'Thrust [N]', 'Drag [N]', 'Mach'};
            case 'Placeholder inputs'
                ph = R.P.placeholder_inputs;
                data = [ph(:,1), cellfun(@valueText, cellfun(@(f) R.P.(f), ph(:,1), 'UniformOutput', false), ...
                        'UniformOutput', false), ph(:,2)];
                columns = {'Input', 'Value', 'Why it is a placeholder'};
            case 'All inputs'
                data = structRows(R.P);  columns = {'Field (units in name)', 'Value'};
            otherwise
                data = structRows(C);  columns = {'Constant', 'Value'};
        end
        data_table.Data = data;  data_table.ColumnName = columns;  data_table.ColumnWidth = 'auto';
    end

%% 6. Export the displayed result (never reruns the model)
    function exportResults(~, ~)
        if isempty(result) || dirty, return; end
        [file, folder] = uiputfile({'*.xlsx', 'Workbook'; '*.mat', 'Complete MATLAB result'; ...
            '*.png', 'Image of this window'}, 'Export displayed result', [vehicle_name '_UI_results.xlsx']);
        if isequal(file, 0), return; end
        try
            [~, ~, extension] = fileparts(file);
            switch lower(extension)
                case '.mat'
                    R = result;  SENS = sens;
                    save(fullfile(folder, file), 'R', 'SENS');
                case '.png'
                    exportapp(fig, fullfile(folder, file));
                otherwise
                    writeResults(result, sens, folder, file);
            end
            status.Text = ['Exported: ' file];
        catch ME
            uialert(fig, ME.message, 'Export failed');
        end
    end

    function closeApp(~, ~)
        if busy
            status.Text = 'Calculation in progress. Close the window after it finishes.';
        else
            delete(fig);
        end
    end
end

%% Small display helpers (no engineering equations here)
function P = viewDefaults(name, C)
% The interactive preset applies to new cases. Explicit saved inputs take precedence.
P = getInputs(name, C, struct('prepress_source', 'bottle'));
end

function handle = plainTable(parent)
handle = uitable(parent, 'RowName', {}, 'ColumnEditable', false, 'FontSize', 12);
end

function rows = sensitivityInputs(P, D)
% R.P owns these inputs so draft edits cannot change a completed baseline.
ranges = P.sensitivity_inputs;
fields = unique([ranges(:,1); {'h_ullage_wall_ox_wm2k';'h_ullage_surface_ox_wm2k'; ...
    'h_ullage_wall_fuel_wm2k';'h_ullage_surface_fuel_wm2k'}], 'stable');
rows = cell(numel(fields), 5);
for i = 1:numel(fields)
    field = fields{i}; d = find(strcmp({D.field},field),1);
    label = field; unit = 'model units'; scale = 1;
    if ~isempty(d)
        label = D(d).label; unit = D(d).unit; scale = D(d).scale;
    end
    offset = uiPressureOffset(field, P);
    rows(i,:) = {label, unit, [], (P.(field) + offset)/scale, []};
    idx = find(strcmp(ranges(:,1),field),1);
    if ~isempty(idx)
        rows{i,3} = (ranges{idx,2} + offset)/scale;
        rows{i,5} = (ranges{idx,3} + offset)/scale;
    end
end
end

function txt = onOff(flag)
if flag, txt = 'On'; else, txt = 'Off'; end
end

function txt = yesNo(flag)
if flag, txt = 'yes'; else, txt = 'no'; end
end

function txt = valueText(v)
if ischar(v), txt = v;
elseif isnumeric(v) || islogical(v), txt = num2str(v);
else, txt = class(v);
end
end

function rows = structRows(S)
% Two-column view of a struct: scalars and text shown, arrays summarized.
names = fieldnames(S);  rows = cell(numel(names), 2);
for i = 1:numel(names)
    value = S.(names{i});
    if (isnumeric(value) || islogical(value)) && isscalar(value)
        shown = sprintf('%.10g', value);
    elseif ischar(value)
        shown = value;
    elseif isnumeric(value) && isempty(value)
        shown = '(empty)';
    elseif isnumeric(value)
        shown = sprintf('[%s] %s', num2str(size(value)), mat2str(value(1:min(4, numel(value))), 5));
    elseif iscell(value)
        shown = sprintf('cell %s', num2str(size(value)));
    elseif isstruct(value)
        shown = 'struct (see the matching data view)';
    else
        shown = class(value);
    end
    rows(i, :) = {names{i}, shown};
end
end

function [data, columns] = historyRows(T, psi)
columns = {'t [s]', 'Bottle p [psia]', 'Bottle T [K]', 'Reg. outlet p [psia]', 'Droop [%]', 'Reg. outlet T [K]', ...
           'Flow [scfm]', 'LOX p [psia]', 'Jet-A p [psia]', 'LOX gas T [K]', 'Jet-A gas T [K]', ...
           'Bottle N2 [kg]', 'LOX ullage N2 [kg]', 'Jet-A ullage N2 [kg]'};
data = num2cell([T.t_s; T.p_bottle_pa*psi; T.T_bottle_K; T.p_reg_out_pa*psi; 100*T.droop; T.T_reg_out_K; ...
                 T.q_scfm; T.p_tank_pa*psi; T.T_ullage_K; T.m_bottle_kg; T.m_ullage_kg]');
end
