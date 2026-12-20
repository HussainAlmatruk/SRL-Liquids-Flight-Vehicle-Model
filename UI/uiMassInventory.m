function inventory = uiMassInventory(parent, C)
% Entry units are local to the form. The saved case always holds kg and m.
[left, right] = uiSplitPane(parent, 'columns', 0.38, [255 280], 'mass');
form = uigridlayout(left, [13 2], 'RowHeight', {26,19,28,19,28,19,28,19,28,19,28,34,68}, ...
    'ColumnWidth', {'1x',58}, 'RowSpacing', 4, 'Scrollable', 'on');
heading = uilabel(form, 'Text', 'Component entry', 'FontWeight', 'bold', 'FontSize', 16, ...
    'FontColor', [0.12 0.33 0.34]);
span(heading,1);
name = textField('Component name', 'e.g. Regulator', 2, 'mass_name');
location = textField('Location or bay name', 'e.g. LOX / Jet-A intertank', 4, 'mass_location');
[mass, mass_unit] = quantityField('Component mass', {'kg','lb'}, 6, 'mass_value');
[station, station_unit] = quantityField('CG station from engine exit, toward nose', {'m','in','ft'}, 8, 'mass_station');
source = textField('Source or notes', 'e.g. Bench scale', 10, 'mass_source');
actions = uigridlayout(form, [1 2], 'Padding', [0 0 0 0], 'ColumnWidth', {'1x', '1x'});
span(actions,12);
save_button = uibutton(actions, 'Text', 'Add component', 'Tag', 'mass_add', 'ButtonPushedFcn', @storeRow);
uibutton(actions, 'Text', 'Clear form', 'Tag', 'mass_clear', 'ButtonPushedFcn', @(~,~) clearForm());
hint = uilabel(form, 'WordWrap', 'on', 'VerticalAlignment', 'top', ...
    'Text', 'Location is a text label. Put a mounting span in notes and enter one CG station from the engine exit. Leave unmeasured values blank.');
span(hint,13);

list = uigridlayout(right, [4 1], 'RowHeight', {28,'1x',34,48});
uilabel(list, 'Text', 'Component inventory', 'FontWeight', 'bold', 'FontSize', 16, ...
    'FontColor', [0.12 0.33 0.34]);
tbl = uitable(list, 'Tag', 'mass_inventory', 'Data', cell(0,5), 'RowName', {}, ...
    'ColumnName', {'Component','Location / bay','Mass [kg]','CG [m]','Source / notes'}, ...
    'ColumnWidth', {'auto','auto',85,112,'auto'}, 'ColumnEditable', false, ...
    'CellSelectionCallback', @selectRow);
tools = uigridlayout(list, [1 2], 'Padding', [0 0 0 0], 'ColumnWidth', {'1x',125});
subtotal = uilabel(tools, 'Tag', 'mass_subtotal', 'WordWrap', 'on');
remove = uibutton(tools, 'Text', 'Remove selected', 'Tag', 'mass_remove', ...
    'Enable', 'off', 'ButtonPushedFcn', @removeRow);
uilabel(list, 'WordWrap', 'on', 'Text', ...
    'Select a row to edit it. Save case keeps the inventory. The simulation uses its separate miscellaneous and plumbing allowance.');
row = [];
inventory = struct('table', tbl, 'setRows', @setRows);
setRows(cell(0,5));

    function field = textField(label, placeholder, n, tag)
        span(uilabel(form, 'Text', label), n);
        field = uieditfield(form, 'text', 'Placeholder', placeholder, 'Tag', tag);
        span(field, n+1);
    end

    function [field, unit] = quantityField(label, choices, n, tag)
        span(uilabel(form, 'Text', label, 'WordWrap', 'on'), n);
        field = uieditfield(form, 'text', 'Placeholder', 'Unmeasured', 'Tag', tag);
        field.Layout.Row = n+1; field.Layout.Column = 1;
        unit = uidropdown(form, 'Items', choices, 'Tag', [tag '_unit']);
        unit.Layout.Row = n+1; unit.Layout.Column = 2;
    end

    function storeRow(~, ~)
        try
            assert(~isempty(strtrim(name.Value)), 'Enter a component name.');
            new_data = validateMassInventory({strtrim(name.Value), strtrim(location.Value), ...
                strtrim(mass.Value), strtrim(station.Value), strtrim(source.Value)});
            if strcmp(mass_unit.Value, 'lb'), new_data{3} = new_data{3} * C.LBM_TO_KG; end
            switch station_unit.Value
                case 'in', new_data{4} = new_data{4} * C.IN_TO_M;
                case 'ft', new_data{4} = new_data{4} * C.FT_TO_M;
            end
            new_data = validateMassInventory(new_data);
        catch ME
            subtotal.Text = ME.message;
            return
        end
        k = row;
        if isempty(k), k = size(tbl.Data,1) + 1; end
        tbl.Data(k,:) = new_data;
        clearForm();
    end

    function selectRow(~, event)
        if isempty(event.Indices), return; end
        row = event.Indices(1,1);
        values = tbl.Data(row,:);
        name.Value = values{1}; location.Value = values{2}; source.Value = values{5};
        mass.Value = num2str(values{3},17); station.Value = num2str(values{4},17);
        mass_unit.Value = 'kg'; station_unit.Value = 'm';
        save_button.Text = 'Update component'; remove.Enable = 'on';
    end

    function removeRow(~, ~)
        if isempty(row), return; end
        tbl.Data(row,:) = [];
        clearForm();
    end

    function setRows(rows)
        tbl.Data = validateMassInventory(rows);
        clearForm();
    end

    function clearForm()
        row = [];
        if isprop(tbl,'Selection'), tbl.Selection = []; end
        name.Value = ''; location.Value = ''; source.Value = ''; mass.Value = ''; station.Value = '';
        save_button.Text = 'Add component'; remove.Enable = 'off';
        masses = tbl.Data(:,3); known = ~cellfun(@isempty, masses);
        subtotal.Text = sprintf('%.3f kg total   ·   %d of %d masses entered', ...
            sum([masses{known}]), nnz(known), numel(known));
    end
end

function span(control, row)
control.Layout.Row = row;
control.Layout.Column = [1 2];
end
