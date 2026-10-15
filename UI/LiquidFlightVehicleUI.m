function fig = LiquidFlightVehicleUI()
% LiquidFlightVehicleUI - Interactive front end to the shared MATLAB model.
% Run this function, edit a group of inputs, then click Run / rerun model.
% No vehicle source files or legacy output files are changed by this app.
%
% File responsibilities:
%   This file: layout, callbacks, tables and plots.
%   uiInputDefinitions: input labels, units, grouping and simple limits.
%   runUIModel: calls the actual sizing / thermal / flight functions.
% Nested callbacks share the draft inputs and last successful result. There
% are no globals, background workers, or dependencies on GUI_Sandbox.
ui_folder = fileparts(mfilename('fullpath'));
model_root = fileparts(ui_folder);
% Keep sibling UI helpers available when a callback changes the current folder.
% This also supports launching directly with the MATLAB editor's Run button.
addpath(ui_folder,fullfile(model_root,'V3_Files'),fullfile(model_root,'Vehicles'));
C = getConstants();
vehicle_name = 'Scorpion';
draft = loadDefaults(vehicle_name);
D = uiInputDefinitions(draft,C);
result = []; dirty = true; busy = false;
input_tables = gobjects(0); section_buttons = gobjects(0);
section_open = []; search_open = []; section_names = {}; selected_tank = 1;
navy = [0.08 0.18 0.31]; pale = [0.95 0.97 0.99];
fig = uifigure('Name','VAPOR | Liquid Flight Vehicle', ...
    'Position',[60 60 1460 900],'Tag','LFV_UI');
try
    fig.Theme = 'light';
catch
    fig.Color = [1 1 1];
end
fig.CloseRequestFcn = @closeApp;
root = uigridlayout(fig,[3 2]);
root.RowHeight = {52,'1x',30}; root.ColumnWidth = {420,'1x'};
root.Padding = [14 10 14 10]; root.BackgroundColor = pale;

%% 1. Header and status: always show whether results match the edited case.
header = uigridlayout(root,[1 6]); header.Layout.Column = [1 2];
header.ColumnWidth = {'1x',130,100,100,100,130}; header.Padding = [0 0 0 0];
brand = uigridlayout(header,[2 1]); brand.RowHeight = {26,16};
brand.Padding = [0 0 0 0]; brand.RowSpacing = 0;
uilabel(brand,'Text','VAPOR','FontSize',24,'FontWeight','bold','FontColor',navy);
uilabel(brand,'Text','Volumetric Analysis & Pressurant Output Report','FontSize',11);
vehicle_picker = uidropdown(header,'Items',{'Scorpion','Taipan'}, ...
    'Value',vehicle_name,'ValueChangedFcn',@changeVehicle,'Tag','vehicle_picker');
load_button = uibutton(header,'Text','Load case','ButtonPushedFcn',@loadCase);
save_button = uibutton(header,'Text','Save case','ButtonPushedFcn',@saveCase);
reset_button = uibutton(header,'Text','Reset inputs','ButtonPushedFcn',@resetInputs);
export_button = uibutton(header,'Text','Export results','Enable','off', ...
    'ButtonPushedFcn',@exportResults,'Tag','export_results');
status = uilabel(root,'Text','Ready. Edit inputs, then run the model.', ...
    'FontWeight','bold','FontColor',navy,'Tag','model_status');
status.Layout.Row = 3; status.Layout.Column = [1 2];

%% 2. Input editor: expand the sections needed for the current design trade.
input_panel = uipanel(root,'Title','Inputs','FontWeight','bold');
input_panel.Layout.Row = 2; input_panel.Layout.Column = 1;
input_grid = uigridlayout(input_panel,[5 1]);
input_grid.RowHeight = {25,30,'1x',90,36};
uilabel(input_grid,'Text','Session edits; vehicle files remain the defaults.');
search_box = uieditfield(input_grid,'text','Placeholder','Search labels or variable names', ...
    'ValueChangedFcn',@filterInputs,'Tag','input_search');
sections_grid = uigridlayout(input_grid,[1 1],'Scrollable','on');
sections_grid.Padding = [0 0 0 0]; sections_grid.RowSpacing = 4;
help_text = uitextarea(input_grid,'Editable','off', ...
    'Value',{'Select a row to see its variable name and purpose.'; ...
    'Values use the units shown. true/false inputs also accept 1/0.'});
run_button = uibutton(input_grid,'Text','Run / rerun model','FontWeight','bold', ...
    'BackgroundColor',navy,'FontColor',[1 1 1],'ButtonPushedFcn',@runNow,'Tag','run_model');

%% 3. Result pages. Axes are created once and redrawn after a successful run.
tabs = uitabgroup(root,'Tag','result_tabs'); tabs.Layout.Row = 2; tabs.Layout.Column = 2;
overview = uitab(tabs,'Title','Overview');
overview_grid = uigridlayout(overview,[4 1]);
overview_grid.RowHeight = {190,'1x',140,65};
cards_grid = uigridlayout(overview_grid,[2 3]);
cards_grid.Padding = [0 0 0 0];
card_titles = {'Burn duration','Liftoff mass','Stack length','Liftoff TWR','Delta-V','Apogee'};
cards = gobjects(1,6); card_imperial = gobjects(1,6);
for i = 1:6
    panel = uipanel(cards_grid,'BackgroundColor',pale);
    card_grid = uigridlayout(panel,[3 1]); card_grid.RowHeight = {18,30,18};
    card_grid.RowSpacing = 2;
    card_grid.Padding = [10 4 10 4];
    uilabel(card_grid,'Text',card_titles{i},'FontColor',navy);
    cards(i) = uilabel(card_grid,'Text','—','FontSize',23,'FontWeight','bold','FontColor',navy);
    card_imperial(i) = uilabel(card_grid,'Text','','FontSize',12,'FontColor',navy);
end
summary_grid = uigridlayout(overview_grid,[1 2]); summary_grid.ColumnWidth = {'1x','1x'};
mass_axes = uiaxes(summary_grid); title(mass_axes,'Liftoff mass breakdown');
summary_table = plainTable(summary_grid); summary_table.Tag = 'overview_values';
constraint_table = plainTable(overview_grid);
overview_note = uitextarea(overview_grid,'Editable','off','Value', ...
    {'Run the model to populate these pages.'; 'Flight estimates use the current aerodynamic assumptions.'});

tanks_tab = uitab(tabs,'Title','Tanks');
tank_grid = uigridlayout(tanks_tab,[2 3]); tank_grid.RowHeight = {'1x',50};
tank_grid.ColumnWidth = {'1x','1x',350};
stack_axes = uiaxes(tank_grid); stack_axes.Tag = 'stack_axes';
stack3_axes = uiaxes(tank_grid); view(stack3_axes,35,20);
tank_details = uigridlayout(tank_grid,[3 1]); tank_details.RowHeight = {32,55,'1x'};
tank_picker = uidropdown(tank_details,'Items',{'LOX','Jet-A','Nitrogen'}, ...
    'ValueChangedFcn',@(source,~) selectTank(find(strcmp(source.Items,source.Value))), ...
    'Tag','tank_picker');
tank_description = uilabel(tank_details,'Text','Run the model, then select a tank or click its drawing.', ...
    'WordWrap','on','FontWeight','bold');
tank_table = plainTable(tank_details); tank_table.Tag = 'tank_specs';
tank_table.ColumnName = {'Specification','Metric','Imperial'};
tank_table.ColumnWidth = {125,115,'auto'};
tank_note = uilabel(tank_grid,'Text', ...
    'Tank envelope only. Future engine/bay/nose lengths are listed under Systems.', 'WordWrap','on');
tank_note.Layout.Row = 2; tank_note.Layout.Column = [1 3];

% Graph selection changes only the view of the cached run. It never reruns
% sizing. Axes keep their data when hidden and expand to fill the available area.
view_tab = uitab(tabs,'Title','View');
view_grid = uigridlayout(view_tab,[1 2]); view_grid.ColumnWidth = {195,'1x'};
graph_options = uigridlayout(view_grid,[15 1],'Scrollable','on');
graph_options.RowHeight = [repmat({27},1,14),{'1x'}];
uilabel(graph_options,'Text','SHOW GRAPHS','FontWeight','bold','FontColor',navy);
graph_names = {'Bottle pressure','Ullage temperature','Bottle temperature','Nitrogen inventory', ...
    'Nitrogen flow','Pressure vs flow','Altitude','Velocity','Acceleration','Thrust', ...
    'Dynamic pressure','Vehicle mass','Mass breakdown'};
graph_checks = gobjects(1,numel(graph_names));
for i = 1:numel(graph_names)
    graph_checks(i) = uicheckbox(graph_options,'Text',graph_names{i}, ...
        'Value',ismember(i,[1 2 7 8]),'ValueChangedFcn',@(~,~) arrangeGraphs(), ...
        'Tag',sprintf('graph_%d',i));
end
plot_grid = uigridlayout(view_grid,[2 2],'Scrollable','on');
graph_panels = gobjects(1,numel(graph_names)); graph_axes = gobjects(size(graph_panels));
for i = 1:numel(graph_names)
    % Hiding a parent panel hides curves and legends too; axes.Visible alone
    % would hide ticks while leaving plotted children visible.
    graph_panels(i) = uipanel(plot_grid,'BorderType','none');
    axes_grid = uigridlayout(graph_panels(i),[1 1]); axes_grid.Padding = [0 0 0 0];
    graph_axes(i) = uiaxes(axes_grid);
    title(graph_axes(i),graph_names{i});
end
thermal_axes = graph_axes(1:6); flight_axes = graph_axes(7:12); view_mass_axes = graph_axes(13);
no_graphs = uilabel(plot_grid,'Text','Select graphs in the left panel.','HorizontalAlignment','center');
no_graphs.Layout.Row = 1; no_graphs.Layout.Column = 1;
arrangeGraphs();

systems_tab = uitab(tabs,'Title','Systems');
systems_grid = uigridlayout(systems_tab,[3 1]); systems_grid.RowHeight = {45,210,'1x'};
uilabel(systems_grid,'Text', ...
    'Vehicle layout. Engine, bay and nose lengths are defined for later use.', ...
    'WordWrap','on','FontWeight','bold');
layout_table = plainTable(systems_grid);
% Empty panels deliberately carry no estimates or completion/status table.
placeholder_grid = uigridlayout(systems_grid,[2 3]);
for placeholder_name = {'Center of gravity','Center of pressure','Stability','Feed system / P&ID','Recovery','Structural loads'}
    uipanel(placeholder_grid,'Title',placeholder_name{1},'FontWeight','bold','BackgroundColor',pale);
end

data_tab = uitab(tabs,'Title','Data & log');
data_grid = uigridlayout(data_tab,[3 1]); data_grid.RowHeight = {32,'1x',95};
data_picker = uidropdown(data_grid,'Items',{'Sizing outputs','Inputs', ...
    'Burn solution','Flight outputs','Flight history','Thermal history','Nitrogen flow', ...
    'Constants','Aerodynamics: 0 deg','Aerodynamics: 2 deg','Aerodynamics: 4 deg'}, ...
    'ValueChangedFcn',@(~,~) showData(),'Tag','data_picker');
data_table = plainTable(data_grid); data_table.Tag = 'all_data';
log_area = uitextarea(data_grid,'Editable','off','FontName','Monospaced', ...
    'Value',{'Run messages and errors appear here.'},'Tag','run_log');
buildInputSections(); showInputs(); showLayout(draft);
fig.UserData = struct('result',result,'dirty',dirty);

%% 4. Input and case callbacks.
    function P = loadDefaults(name)
        original_folder = pwd;
        cleanup = onCleanup(@() cd(original_folder));
        cd(model_root);
        P = getInputs(name,C);
    end

    function buildInputSections()
        % One button and table per section. Fixed pixel heights make the input
        % pane scroll naturally; closing a section gives its space back.
        delete(sections_grid.Children);
        design_groups = {'Burn and limits','Pressures','Vehicle mass','Propellant loading', ...
            'Geometry and gaps','Tank construction','Future layout'};
        hardware_groups = {'Engine','CEA source','Nitrogen bottle'};
        order = [design_groups,hardware_groups, ...
            {'Propellants','Materials','Thermal model','Flow conversion','Numerical settings'}];
        available = unique({D.group},'stable');
        % New catalogue groups appear at the bottom until placed in this order.
        section_names = [order(ismember(order,available)),available(~ismember(available,order))];
        section_names{end+1} = 'Physical constants';
        section_open = ismember(section_names,{'Burn and limits','Pressures'});
        search_open = true(size(section_open));
        input_tables = gobjects(1,numel(section_names));
        section_buttons = gobjects(1,numel(section_names));
        section_category = ''; next_row = 0; heights = {};
        for j = 1:numel(section_names)
            name = section_names{j};
            if ismember(name,design_groups)
                category = 'DESIGN INPUTS';
            elseif ismember(name,hardware_groups)
                category = 'ENGINE & HARDWARE';
            else
                category = 'PROPERTIES & MODEL SETTINGS';
            end
            if ~strcmp(section_category,category)
                next_row = next_row+1; heights{next_row} = 26; %#ok<AGROW>
                heading = uilabel(sections_grid,'Text',category,'FontWeight','bold','FontColor',navy);
                heading.Layout.Row = next_row; section_category = category;
            end
            next_row = next_row+1; heights{next_row} = 34; %#ok<AGROW>
            section_grid = uigridlayout(sections_grid,[2 1]); section_grid.Layout.Row = next_row;
            section_grid.Padding = [0 0 0 0]; section_grid.RowSpacing = 0;
            section_grid.RowHeight = {34,0};
            section_buttons(j) = uibutton(section_grid,'HorizontalAlignment','left', ...
                'FontWeight','bold','ButtonPushedFcn',@(~,~) toggleSection(j), ...
                'Tag',['section_' strrep(name,' ','_')]);
            input_tables(j) = uitable(section_grid,'ColumnName',{'Input','Value','Unit'}, ...
                'ColumnEditable',[false true false],'ColumnWidth',{186,88,88},'RowName',{}, ...
                'CellEditCallback',@editInput,'CellSelectionCallback',@describeInput,'Tag','input_table');
            if strcmp(name,'Physical constants')
                input_tables(j).ColumnEditable = false;
                input_tables(j).ColumnName = {'Constant (units in name)','Value'};
                input_tables(j).ColumnWidth = {250,'auto'};
                input_tables(j).Data = structRows(C);
                input_tables(j).CellSelectionCallback = [];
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

    function filterInputs(~,~)
        % Search opens matching sections without losing the unfiltered layout.
        search_open = true(size(section_open));
        showInputs();
    end

    function showInputs()
        query = lower(strtrim(search_box.Value));
        for section = 1:numel(section_names)
            name = section_names{section}; input_table = input_tables(section);
            if strcmp(name,'Physical constants')
                constants = structRows(C);
                input_table.Data = constants(contains(lower(string(constants(:,1))),query),:);
                count = size(input_table.Data,1);
            else
                matches = strcmp({D.group},name)' & ...
                    (contains(lower(string({D.label})),query)' | contains(lower(string({D.field})),query)');
                indices = find(matches);
                % Store row-to-field mapping on each table, so filtering cannot
                % redirect an edit to a different input section.
                input_table.UserData = indices;
                count = numel(indices); rows = cell(count,3);
                for j = 1:count
                    d = D(indices(j)); value = draft.(d.field);
                    if strcmp(d.field,'t_burn_s') && automaticBurn() && dirty
                        text_value = 'Run to solve';
                    elseif islogical(value)
                        text_value = char(string(value));
                    elseif isnumeric(value)
                        text_value = sprintf('%.12g',value/d.scale);
                    else
                        text_value = value;
                    end
                    rows(j,:) = {d.label,text_value,d.unit};
                end
                input_table.Data = rows;
            end
            expanded = section_open(section);
            if ~isempty(query), expanded = search_open(section) && count>0; end
            table_height = 0; symbol = '+'; input_table.Visible = 'off';
            if expanded && count>0
                table_height = 27+25*count; symbol = '-'; input_table.Visible = 'on';
            end
            section_buttons(section).Text = sprintf('[%s] %s',symbol,name);
            input_table.Parent.RowHeight = {34,table_height};
            sections_grid.RowHeight{input_table.Parent.Layout.Row} = 34+table_height;
            input_table.Parent.Visible = 'on';
            if ~isempty(query) && count == 0
                input_table.Parent.Visible = 'off';
                sections_grid.RowHeight{input_table.Parent.Layout.Row} = 0;
            end
        end
    end

    function yes = automaticBurn()
        yes = isfield(draft,'solve_burn_time') && draft.solve_burn_time;
    end

    function describeInput(source,event)
        if isempty(event.Indices), return; end
        d = D(source.UserData(event.Indices(1)));
        help_text.Value = {d.field;d.note;['Display unit: ' d.unit]};
    end

    function editInput(source,event)
        d = D(source.UserData(event.Indices(1)));
        try
            assert(~(strcmp(d.field,'t_burn_s') && automaticBurn()), ...
                'Burn duration is calculated. Turn off Solve longest feasible burn to enter it manually.');
            raw = char(string(event.NewData));
            if ischar(draft.(d.field))
                value = raw;
            elseif islogical(draft.(d.field)) || strcmp(d.field,'prescribe_t')
                assert(ismember(lower(raw),{'true','false','1','0'}),'Enter true/false or 1/0.');
                value = ismember(lower(raw),{'true','1'});
            else
                value = str2double(raw)*d.scale;
                unresolved = strcmp(d.field,'t_burn_s') && strcmpi(raw,'nan');
                assert(unresolved || (isfinite(value) && value>=d.minimum && value<=d.maximum), ...
                    'Enter a number within [%g, %g] %s.',d.minimum/d.scale,d.maximum/d.scale,d.unit);
            end
            draft.(d.field) = value;
            markDirty(); showLayout(draft);
        catch ME
            help_text.Value = {d.field;ME.message};
        end
        showInputs();
    end

    function markDirty()
        dirty = true; export_button.Enable = 'off';
        status.Text = 'Inputs changed. Rerun required; visible results are from the last successful run.';
        status.FontColor = [0.65 0.34 0.04];
        fig.UserData = struct('result',result,'dirty',dirty);
        showInputs();
    end

    function changeVehicle(~,~)
        vehicle_name = vehicle_picker.Value;
        resetInputs();
    end

    function resetInputs(~,~)
        draft = loadDefaults(vehicle_name); D = uiInputDefinitions(draft,C);
        search_box.Value = ''; buildInputSections(); showLayout(draft); markDirty();
    end

    function edits = snapshotInputs()
        % Save every editable value, not just differences from today's defaults.
        edits = struct();
        for j = 1:numel(D), edits.(D(j).field) = draft.(D(j).field); end
        % Aerodynamics always comes from the vehicle's source file, so a
        % saved case cannot silently replace a newer aerodynamic dataset.
    end

    function saveCase(~,~)
        [file,folder] = uiputfile('*.mat','Save input case',[vehicle_name '_case.mat']);
        if isequal(file,0), return; end
        input_case = struct('vehicle_name',vehicle_name,'inputs',snapshotInputs());
        save(fullfile(folder,file),'input_case');
        status.Text = ['Input case saved: ' file '. Rerun if inputs have changed.'];
    end

    function loadCase(~,~)
        [file,folder] = uigetfile('*.mat','Load input case');
        if isequal(file,0), return; end
        try
            loaded = load(fullfile(folder,file),'input_case');
            input_case = loaded.input_case;
            assert(ismember(input_case.vehicle_name,{'Scorpion','Taipan'}),'Unknown vehicle.');
            candidate = loadDefaults(input_case.vehicle_name);
            aero_names = intersect(fieldnames(input_case.inputs), ...
                {'rasaero_data_0_AoA','rasaero_data_2_AoA','rasaero_data_4_AoA'});
            input_case.inputs = rmfield(input_case.inputs,aero_names);
            uiInputDefinitions(candidate,C,input_case.inputs); % Validate before changing app state.
            names = fieldnames(input_case.inputs);
            for j = 1:numel(names)
                assert(isfield(candidate,names{j}),'Unknown input: %s',names{j});
                candidate.(names{j}) = input_case.inputs.(names{j});
            end
            vehicle_name = input_case.vehicle_name; vehicle_picker.Value = vehicle_name;
            draft = candidate; D = uiInputDefinitions(draft,C);
            search_box.Value = ''; buildInputSections(); showLayout(draft); markDirty();
            help_text.Value = {'Case loaded. Click Run / rerun model to validate and calculate.'};
            if ~isempty(aero_names)
                help_text.Value{end+1} = 'Aerodynamic tables in this older case were skipped; the vehicle source data will be used.';
            end
        catch ME
            uialert(fig,ME.message,'Could not load case');
        end
    end

%% 5. Run and render callbacks. A failed run never replaces good results.
    function runNow(~,~)
        if busy, return; end
        busy = true; setControls('off');
        previous_result = result;
        try
            next = runUIModel(vehicle_name,snapshotInputs(),@showProgress);
            result = next; dirty = false;
            renderResults();
            draft.t_burn_s = result.inputs.t_burn_s;
            showInputs();
            status.Text = sprintf('%s | Completed %s | burn %.2f s', ...
                result.vehicle_name,result.completed_at,result.inputs.t_burn_s);
            status.FontColor = navy;
            fig.UserData = struct('result',result,'dirty',dirty);
        catch ME
            result = previous_result;
            dirty = true; export_button.Enable = 'off';
            status.Text = ['Run failed: ' ME.message]; status.FontColor = [0.7 0.12 0.1];
            log_area.Value = splitlines(string(getReport(ME,'basic','hyperlinks','off')));
            fig.UserData = struct('result',result,'dirty',dirty);
            showInputs();
        end
        finishRun();
    end

    function showProgress(message)
        status.Text = message; status.FontColor = navy; drawnow;
    end

    function finishRun()
        if ~isvalid(fig), return; end
        busy = false; setControls('on');
        if ~isempty(result) && ~dirty, export_button.Enable = 'on'; end
    end

    function setControls(enabled)
        controls = [vehicle_picker,load_button,save_button,reset_button, ...
            search_box,input_tables,section_buttons,run_button];
        for j = 1:numel(controls), controls(j).Enable = enabled; end
        export_button.Enable = 'off';
    end

    function renderResults()
        P = result.inputs; S = result.sizing; F = result.flight;
        card_values = {sprintf('%.2f s',P.t_burn_s),sprintf('%.2f kg',S.m_total_kg), ...
            sprintf('%.3f m',S.l_total_vehicle_m),sprintf('%.2f',S.twr_ratio), ...
            sprintf('%.0f m/s',S.delta_v_ms),sprintf('%.0f m',F.h_max_m)};
        imperial_values = {'',sprintf('%.2f lb',S.m_total_kg/C.LBM_TO_KG), ...
            sprintf('%.2f ft',S.l_total_vehicle_m/C.FT_TO_M),'', ...
            sprintf('%.0f ft/s',S.delta_v_ms/C.FT_TO_M),sprintf('%.0f ft',F.h_max_m/C.FT_TO_M)};
        for j = 1:6
            cards(j).Text = card_values{j}; card_imperial(j).Text = imperial_values{j};
        end
        masses = [S.m_ox_kg,S.m_fuel_kg,0, ...
            S.m_empty_ox_tank_kg,S.m_empty_fuel_tank_kg,S.m_empty_pressurant_tank_kg,S.m_misc_and_plumbing_kg];
        % Nitrogen remains onboard: get its loaded mass from total minus the
        % actual liquid and hardware masses, not expelled-gas bookkeeping.
        masses(3) = S.m_total_kg-sum(masses([1 2 4 5 6 7]));
        mass_labels = {'LOX','Jet-A','Nitrogen','LOX tank','Jet-A tank','N2 bottle','Misc / plumbing'};
        if isfield(P,'m_additional_dry_kg') && P.m_additional_dry_kg > 0
            % The sizing output includes added mass in misc/plumbing. Split it
            % out here for display only; do not count it a second time.
            masses(7) = masses(7)-P.m_additional_dry_kg;
            masses(8) = P.m_additional_dry_kg;
            mass_labels{8} = 'Added vehicle mass';
        end
        for ax = [mass_axes view_mass_axes]
            cla(ax); barh(ax,masses,'FaceColor',navy); ax.YTick = 1:numel(masses);
            ax.YTickLabel = mass_labels;
            % Each bar carries both units; the axis remains in kg.
            for j = 1:numel(masses)
                text(ax,masses(j),j,sprintf(' %.2f kg / %.2f lb',masses(j),masses(j)/C.LBM_TO_KG), ...
                    'FontSize',9,'VerticalAlignment','middle');
            end
            xlim(ax,[0,max(masses)*2]);
            xlabel(ax,'Mass [kg]'); title(ax,'Liftoff mass breakdown'); grid(ax,'on');
        end
        % These are unit conversions of the shared model results, not new
        % engineering estimates. Seconds and ratios need no second unit.
        rows = [dualRow('Thrust',P.f_thrust_n,'N',P.f_thrust_n/C.LBF_TO_N,'lbf'); ...
            {'Specific impulse',sprintf('%.2f s',P.i_sp_s),'—'}; ...
            dualRow('Propellant flow',S.m_dot_total_kgs,'kg/s',S.m_dot_total_kgs/C.LBM_TO_KG,'lb/s'); ...
            dualRow('Final mass',S.m_final_kg,'kg',S.m_final_kg/C.LBM_TO_KG,'lb'); ...
            dualRow('Maximum drag',F.f_drag_max_n,'N',F.f_drag_max_n/C.LBF_TO_N,'lbf'); ...
            dualRow('Max dynamic pressure',F.maxq_pa/1000,'kPa',F.maxq_pa/C.PSI_TO_PA,'psi'); ...
            dualRow('LOX mass',S.m_ox_kg,'kg',S.m_ox_kg/C.LBM_TO_KG,'lb'); ...
            dualRow('Jet-A mass',S.m_fuel_kg,'kg',S.m_fuel_kg/C.LBM_TO_KG,'lb'); ...
            dualRow('Loaded nitrogen',masses(3),'kg',masses(3)/C.LBM_TO_KG,'lb'); ...
            dualRow('LOX liquid volume',S.v_ox_m3*1000,'L',S.v_ox_m3/C.IN_TO_M^3,'in^3'); ...
            dualRow('Jet-A liquid volume',S.v_fuel_m3*1000,'L',S.v_fuel_m3/C.IN_TO_M^3,'in^3')];
        if isfield(P,'f_reference_ideal_n')
            rows(end+1,:) = dualRow('Ideal thrust',P.f_reference_ideal_n,'N',P.f_reference_ideal_n/C.LBF_TO_N,'lbf');
        end
        if isfield(P,'m_additional_dry_kg')
            rows(end+1,:) = dualRow('Added vehicle mass',P.m_additional_dry_kg,'kg',P.m_additional_dry_kg/C.LBM_TO_KG,'lb');
        end
        summary_table.Data = rows;
        summary_table.ColumnName = {'Quantity','Metric','Imperial'};
        summary_table.ColumnWidth = {160,105,105};
        checks = result.constraints;
        check_rows = cell(height(checks),4);
        for j = 1:height(checks)
            actual = checks.Actual(j); limit_value = checks.Limit(j);
            if j == 1
                actual_text = sprintf('%.3f m / %.2f ft',actual,actual/C.FT_TO_M);
                limit_text = sprintf('<= %.3f m / %.2f ft',limit_value,limit_value/C.FT_TO_M);
            elseif j == 3
                actual_text = sprintf('%.0f kPa / %.0f psia',actual*C.PSI_TO_PA/1000,actual);
                limit_text = sprintf('>= %.0f kPa / %.0f psia',limit_value*C.PSI_TO_PA/1000,limit_value);
            elseif j == 2
                actual_text = sprintf('%.2f',actual); limit_text = sprintf('>= %.2f',limit_value);
            else
                actual_text = sprintf('%.2f s',actual); limit_text = sprintf('<= %.2f s',limit_value);
            end
            check_rows(j,:) = {checks.Constraint{j},actual_text,limit_text,checks.Status{j}};
        end
        constraint_table.Data = check_rows;
        constraint_table.ColumnName = {'Constraint','Actual','Limit','Result'};
        constraint_table.ColumnWidth = {170,210,235,'auto'};
        if isfield(P,'burn_solution')
            limit = ['Burn limit: ' P.burn_solution.limiting_constraint '.'];
        else
            limit = 'Burn duration entered manually; check the constraint table.';
        end
        overview_note.Value = {limit; 'Length covers tanks, active gaps and allowance. Future sections are excluded.'; ...
            'Flight uses the current 4-inch aerodynamic dataset; an 8-inch dataset is still needed.'};
        selectTank(selected_tank);
        plotThermal(); plotFlight(); arrangeGraphs(); showLayout(P); showData();
        log_area.Value = splitlines(string(result.log));
    end

    function plotThermal()
        S = result.sizing; P = result.inputs; t = S.t_history_s;
        plotLines(thermal_axes(1),t,S.p_pt_history_pa/C.PSI_TO_PA,'Bottle pressure','Time [s]','Pressure [psia]',{});
        if ~isempty(S.p_pt_history_pa)
            required = max(P.p_op_ox_tank_pa,P.p_op_fuel_tank_pa);
            if isfield(P,'p_pressurant_min_pa'), required = P.p_pressurant_min_pa; end
            yline(thermal_axes(1),required/C.PSI_TO_PA,'--','Required');
        end
        plotLines(thermal_axes(2),t,[S.T_ox_history_K;S.T_fuel_history_K]', ...
            'Ullage gas temperature','Time [s]','Temperature [K]',{'LOX','Jet-A'});
        plotLines(thermal_axes(3),t,[S.T_pt_history_K;S.T_wall_history_K]', ...
            'Nitrogen bottle temperature','Time [s]','Temperature [K]',{'Gas','Wall'});
        T = result.thermal_table;
        if ismember('total_nitrogen_kg',T.Properties.VariableNames)
            y = [S.m_pt_history_kg;S.m_ox_ullage_history_kg;S.m_fuel_ullage_history_kg;T.total_nitrogen_kg']';
        else
            y = [];
        end
        plotLines(thermal_axes(4),t,y,'Nitrogen inventory','Time [s]','Mass [kg]',{'Bottle','LOX ullage','Jet-A ullage','Total'});
        Q = result.flow_table;
        if isempty(Q)
            plotLines(thermal_axes(5),[],[],'Nitrogen flow','Time [s]','Flow [SCFM]',{});
            plotLines(thermal_axes(6),[],[],'Bottle pressure vs flow','Flow [SCFM]','Pressure [psia]',{});
        else
            plotLines(thermal_axes(5),Q.time_s,Q{:,5:7},'Nitrogen flow','Time [s]','Flow [SCFM]',{'Bottle out','LOX in','Jet-A in'});
            pressure = (S.p_pt_history_pa(1:end-1)+S.p_pt_history_pa(2:end))'/2/C.PSI_TO_PA;
            plotLines(thermal_axes(6),Q{:,5:7},repmat(pressure,1,3), ...
                'Bottle pressure vs flow','Flow [SCFM]','Pressure [psia]',{'Total','LOX','Jet-A'});
        end
    end

    function plotFlight()
        T = result.flight_table;
        fields = {'altitude_m','velocity_ms','acceleration_ms2','thrust_n','dynamic_pressure_pa','mass_kg'};
        titles = {'Altitude above launch','Vertical velocity','Vertical acceleration','Net thrust','Dynamic pressure','Vehicle mass'};
        units = {'Altitude [m]','Velocity [m/s]','Acceleration [m/s^2]','Thrust [N]','Pressure [Pa]','Mass [kg]'};
        for j = 1:6
            y = [];
            if ismember(fields{j},T.Properties.VariableNames), y = T.(fields{j}); end
            plotLines(flight_axes(j),T.time_s,y,titles{j},'Time [s]',units{j},{});
            if ~isempty(y), xline(flight_axes(j),result.inputs.t_burn_s,'--','Burnout'); end
        end
    end

    function arrangeGraphs()
        selected = find([graph_checks.Value]);
        % Reset positions before reducing the grid dimensions. Many selected
        % plots scroll vertically instead of becoming unreadably small.
        for j = 1:numel(graph_panels)
            graph_panels(j).Visible = 'off';
            graph_panels(j).Layout.Row = 1; graph_panels(j).Layout.Column = 1;
        end
        columns = min(2,max(1,numel(selected)));
        rows = max(1,ceil(numel(selected)/columns));
        plot_grid.ColumnWidth = repmat({'1x'},1,columns);
        if numel(selected)>4, plot_grid.RowHeight = repmat({270},1,rows);
        else, plot_grid.RowHeight = repmat({'1x'},1,rows); end
        no_graphs.Visible = isempty(selected);
        for j = 1:numel(selected)
            panel = graph_panels(selected(j));
            panel.Layout.Row = ceil(j/columns); panel.Layout.Column = mod(j-1,columns)+1;
            panel.Visible = 'on';
        end
    end

    function selectTank(index)
        selected_tank = index; tank_picker.Value = tank_picker.Items{index};
        if isempty(result), return; end
        S = result.sizing; P = result.inputs;
        drawTanks(stack_axes,stack3_axes,S,P,index,@selectTank);
        % Select from the actual returned tank dimensions; no sandbox sizing.
        diameter_m = [S.d_ox_tank_m,S.d_fuel_tank_m,S.d_pressurant_tank_outer_m];
        wall_m = [S.t_cyl_ox_m,S.t_cyl_fuel_m,S.t_pressurant_tank_m];
        length_m = [S.l_ox_tank_total_m,S.l_fuel_tank_total_m,S.l_pressurant_tank_total_m];
        cylinder_m = [S.l_cyl_ox_m,S.l_cyl_fuel_m,S.l_cyl_pressurant_m];
        volume_m3 = [S.v_total_ox_tank_m3,S.v_total_fuel_tank_m3,S.v_pressurant_tank_m3];
        empty_kg = [S.m_empty_ox_tank_kg,S.m_empty_fuel_tank_kg,S.m_empty_pressurant_tank_kg];
        pressure_pa = [P.p_op_ox_tank_pa,P.p_op_fuel_tank_pa,P.p_storage_pressurant_pa];
        rows = [dualRow('Outer diameter',diameter_m(index)*1000,'mm',diameter_m(index)/C.IN_TO_M,'in'); ...
            dualRow('Wall thickness',wall_m(index)*1000,'mm',wall_m(index)/C.IN_TO_M,'in'); ...
            dualRow('Total length',length_m(index)*1000,'mm',length_m(index)/C.IN_TO_M,'in'); ...
            dualRow('Cylinder length',cylinder_m(index)*1000,'mm',cylinder_m(index)/C.IN_TO_M,'in'); ...
            dualRow('Capacity',volume_m3(index)*1000,'L',volume_m3(index)/C.IN_TO_M^3,'in^3'); ...
            dualRow('Empty mass',empty_kg(index),'kg',empty_kg(index)/C.LBM_TO_KG,'lb')];
        pressure_label = 'Tank pressure';
        if index == 3, pressure_label = 'Fill pressure'; end
        rows(end+1,:) = dualRow(pressure_label,pressure_pa(index)/1e6,'MPa abs',pressure_pa(index)/C.PSI_TO_PA,'psia');
        if index < 3
            liquid_kg = [S.m_ox_kg,S.m_fuel_kg]; liquid_m3 = [S.v_ox_m3,S.v_fuel_m3];
            rows(end+1,:) = dualRow('Liquid mass',liquid_kg(index),'kg',liquid_kg(index)/C.LBM_TO_KG,'lb');
            rows(end+1,:) = dualRow('Liquid volume',liquid_m3(index)*1000,'L',liquid_m3(index)/C.IN_TO_M^3,'in^3');
            tank_description.Text = [tank_picker.Value ' tank'];
        else
            tank_description.Text = 'Nitrogen cylinder';
            if P.use_cots_tank && isfield(P,'pressurant_tank_name')
                tank_description.Text = strrep(P.pressurant_tank_name,' reference','');
            end
            if ~isempty(S.m_pt_history_kg)
                rows(end+1,:) = dualRow('Initial bottle gas',S.m_pt_history_kg(1),'kg',S.m_pt_history_kg(1)/C.LBM_TO_KG,'lb');
            end
        end
        tank_table.Data = rows;
    end

    function showLayout(P)
        fields = {'l_engine_m','gap_engine_lox_m','gap_lox_fuel_m','gap_fuel_pres_m', ...
            'l_avionics_bay_m','l_recovery_bay_m','l_nose_cone_m'};
        labels = {'Engine','Engine-bay space','LOX to Jet-A gap','Jet-A to nitrogen gap', ...
            'Avionics bay','Recovery bay','Nose cone'};
        rows = cell(0,3);
        for j = 1:numel(fields)
            if isfield(P,fields{j})
                rows(end+1,:) = dualRow(labels{j},P.(fields{j})*1000,'mm',P.(fields{j})/C.IN_TO_M,'in'); %#ok<AGROW>
            end
        end
        layout_table.Data = rows; layout_table.ColumnName = {'Section','Metric','Imperial'};
        layout_table.ColumnWidth = {250,160,'auto'};
    end

    function showData()
        if isempty(result), return; end
        choice = data_picker.Value;
        switch choice
            case 'Sizing outputs', data = structRows(result.sizing);
            case 'Flight outputs', data = structRows(result.flight);
            case 'Inputs', data = structRows(result.inputs);
            case 'Burn solution'
                data = {'Status','Burn duration entered manually'};
                if isfield(result.inputs,'burn_solution'), data = structRows(result.inputs.burn_solution); end
            case 'Flight history', data = result.flight_table;
            case 'Thermal history', data = result.thermal_table;
            case 'Nitrogen flow', data = result.flow_table;
            case 'Constants', data = structRows(result.constants);
            otherwise
                angle = regexp(choice,'[024]','match','once');
                data = result.inputs.(['rasaero_data_' angle '_AoA']);
        end
        data_table.Data = data;
        if istable(data)
            data_table.ColumnName = data.Properties.VariableNames;
            data_table.ColumnWidth = 'auto';
        else
            data_table.ColumnName = {'Variable (units in name)','Value / location'};
            data_table.ColumnWidth = {330,'auto'};
        end
    end

%% 6. Export only the displayed successful result; never rerun on export.
    function exportResults(~,~)
        if isempty(result) || dirty, return; end
        [file,folder] = uiputfile({'*.xlsx','Workbook';'*.mat','Complete MATLAB result'; ...
            '*.png','Current page image'}, ...
            'Export displayed result',[vehicle_name '_UI_results.xlsx']);
        if isequal(file,0), return; end
        try
            destination = fullfile(folder,file);
            [~,~,extension] = fileparts(destination);
            if strcmpi(extension,'.mat')
                save(destination,'result');
            elseif strcmpi(extension,'.png')
                exportapp(fig,destination);
            else
                % Replace an explicitly selected workbook as a whole, so a
                % shorter new trajectory cannot leave stale rows behind.
                writecell(structRows(result.sizing),destination,'Sheet','Sizing','WriteMode','replacefile');
                writecell(structRows(result.inputs),destination,'Sheet','Inputs');
                writecell(structRows(result.flight),destination,'Sheet','Flight summary');
                writetable(result.constraints,destination,'Sheet','Constraints');
                writetable(result.flight_table,destination,'Sheet','Flight');
                writetable(result.thermal_table,destination,'Sheet','Thermal');
                if ~isempty(result.flow_table), writetable(result.flow_table,destination,'Sheet','Nitrogen flow'); end
                writecell(structRows(result.constants),destination,'Sheet','Constants');
                if isfield(result.inputs,'burn_solution')
                    writecell(structRows(result.inputs.burn_solution),destination,'Sheet','Burn solution');
                end
                for angle = [0 2 4]
                    writetable(result.inputs.(sprintf('rasaero_data_%d_AoA',angle)), ...
                        destination,'Sheet',sprintf('Aero %d deg',angle));
                end
            end
            status.Text = ['Exported displayed result: ' file];
        catch ME
            uialert(fig,ME.message,'Export failed');
        end
    end

    function closeApp(~,~)
        if busy
            status.Text = 'Calculation in progress. Close the window after this run finishes.';
        else
            delete(fig);
        end
    end
end

%% Small display helpers. These do not contain sizing or engine equations.
function handle = plainTable(parent)
handle = uitable(parent,'RowName',{},'ColumnEditable',false,'FontSize',12);
end

function rows = structRows(S)
names = fieldnames(S); rows = cell(numel(names),2);
for i = 1:numel(names)
    value = S.(names{i});
    if isnumeric(value) || islogical(value)
        if isscalar(value)
            display_value = value;
        elseif isempty(value)
            display_value = 'Not available';
        else
            display_value = sprintf('%d samples; see history tables / MAT export',numel(value));
        end
    elseif ischar(value)
        display_value = value;
    elseif istable(value)
        display_value = sprintf('%d rows; see aerodynamic data',height(value));
    elseif isstruct(value)
        display_value = 'See Burn solution';
    else
        display_value = char(string(value));
    end
    rows(i,:) = {names{i},display_value};
end
end

function plotLines(ax,x,y,title_text,x_text,y_text,labels)
cla(ax); legend(ax,'off');
if isempty(x) || isempty(y)
    text(ax,0.5,0.5,'Not returned by the selected model','Units','normalized', ...
        'HorizontalAlignment','center','FontSize',11);
else
    plot(ax,x,y,'LineWidth',1.4);
    if ~isempty(labels), legend(ax,labels,'Location','best','FontSize',9); end
end
title(ax,title_text); xlabel(ax,x_text); ylabel(ax,y_text); grid(ax,'on');
end

function row = dualRow(label,metric_value,metric_unit,imperial_value,imperial_unit)
% Keep units next to every value, including saved screenshots of the tables.
% Decimal notation is easier to scan than exponents for these engineering
% readouts. Trim trailing decimal zeros; the original precision stays in Data.
metric_text = regexprep(sprintf('%.3f',metric_value),'\.?0+$','');
imperial_text = regexprep(sprintf('%.3f',imperial_value),'\.?0+$','');
row = {label,[metric_text ' ' metric_unit],[imperial_text ' ' imperial_unit]};
end

function drawTanks(ax2,ax3,S,P,selected,selectTank)
% Use the returned cylinder and total lengths to draw the end-cap height.
% Propellant caps are ellipsoidal; the bottle uses its modeled envelope. The COTS
% length includes its valve: its drawing is an envelope, not supplier CAD.
cla(ax2); cla(ax3); hold(ax2,'on'); hold(ax3,'on');
ax2.Interactions = []; % A normal click selects a tank instead of panning.
diameters = [S.d_ox_tank_m,S.d_fuel_tank_m,S.d_pressurant_tank_outer_m];
lengths = [S.l_ox_tank_total_m,S.l_fuel_tank_total_m,S.l_pressurant_tank_total_m];
cylinders = [S.l_cyl_ox_m,S.l_cyl_fuel_m,S.l_cyl_pressurant_m];
bottoms = [0,lengths(1)+P.gap_lox_fuel_m, ...
    lengths(1)+P.gap_lox_fuel_m+lengths(2)+P.gap_fuel_pres_m];
colors = [0.1 0.45 0.75;0.25 0.62 0.46;0.8 0.57 0.13];
names = {'LOX','Jet-A','Nitrogen'};
theta = linspace(0,2*pi,40);
for i = 1:3
    radius_m = diameters(i)/2;
    cap_m = (lengths(i)-cylinders(i))/2;
    phi = linspace(-pi/2,pi/2,35);
    z_m = [cap_m+cap_m*sin(phi(phi<=0)), lengths(i)-cap_m+cap_m*sin(phi(phi>=0))]+bottoms(i);
    r_m = [radius_m*cos(phi(phi<=0)),radius_m*cos(phi(phi>=0))];
    line_width = 1; if i == selected, line_width = 3; end
    fill(ax2,[r_m,-fliplr(r_m)],[z_m,fliplr(z_m)],colors(i,:), ...
        'FaceAlpha',0.8,'DisplayName',names{i},'LineWidth',line_width, ...
        'ButtonDownFcn',@(~,~) selectTank(i),'Tag',sprintf('tank_%d',i));
    text(ax2,radius_m+0.025,bottoms(i)+lengths(i)/2,names{i}, ...
        'ButtonDownFcn',@(~,~) selectTank(i));
    surf(ax3,r_m'*cos(theta),r_m'*sin(theta),repmat(z_m',1,numel(theta)), ...
        'FaceColor',colors(i,:),'EdgeColor','none','FaceAlpha',0.8, ...
        'ButtonDownFcn',@(~,~) selectTank(i));
end
hold(ax2,'off'); hold(ax3,'off'); axis(ax2,'equal'); axis(ax3,'equal');
grid(ax2,'on'); grid(ax3,'on'); view(ax3,35,20);
xlim(ax2,[-0.25 0.45]); ylim(ax2,[-0.05,sum(lengths)+P.gap_lox_fuel_m+P.gap_fuel_pres_m+0.1]);
xlabel(ax2,'Radius [m]'); ylabel(ax2,'Height above LOX base [m]'); title(ax2,'Tank stack envelope');
xlabel(ax3,'X [m]'); ylabel(ax3,'Y [m]'); zlabel(ax3,'Height [m]'); title(ax3,'3D envelope');
end
