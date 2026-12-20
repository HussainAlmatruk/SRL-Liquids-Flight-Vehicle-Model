function refresh = uiPlotGrid(parent, names, panels, prefix, drawPanel)
% Checkboxes own the visible set. Redraw only new axes when toggling or resizing.
layout = uigridlayout(parent, [2 1], 'RowHeight', {52,'1x'}, 'Padding', [4 4 4 4]);
controls = uigridlayout(layout, [1 numel(names)], 'Padding', [2 1 2 1], ...
    'RowSpacing', 2, 'ColumnSpacing', 6);
host = uipanel(layout, 'BorderType', 'none', 'AutoResizeChildren', 'off');
plots = uigridlayout(host, [1 1], 'Scrollable', 'on', 'Padding', [0 0 0 0], ...
    'ColumnSpacing', 6, 'RowSpacing', 6);
checks = gobjects(size(names));
axes_list = gobjects(size(names));
empty_note = uilabel(plots, 'Text', 'Select a plot above.', 'HorizontalAlignment', 'center');
for i = 1:numel(names)
    checks(i) = uicheckbox(controls, 'Text', names{i}, 'Value', true, ...
        'Tag', ['toggle_' prefix '_' panels{i}], 'ValueChangedFcn', @(~,~) arrange());
end
host.SizeChangedFcn = @(~,~) arrange();
refresh = @redraw;
arrange();

    function arrange()
        width = max(1, host.Position(3));
        n_controls = max(1, min(numel(names), floor(width / 136)));
        n_rows = ceil(numel(names)/n_controls);
        for k = 1:numel(names)
            checks(k).Layout.Row = ceil(k/n_controls);
            checks(k).Layout.Column = mod(k-1,n_controls)+1;
        end
        controls.RowHeight = repmat({22}, 1, n_rows);
        controls.ColumnWidth = repmat({'1x'}, 1, n_controls);
        layout.RowHeight = {n_rows*24+2, '1x'};

        active = find([checks.Value]);
        removed = ~[checks.Value] & isgraphics(axes_list);
        delete(axes_list(removed));
        if isempty(active)
            empty_note.Visible = 'on';
            plots.RowHeight = {'1x'};  plots.ColumnWidth = {'1x'};
            return
        end
        empty_note.Visible = 'off';
        columns = min(numel(active), max(1, min(3, floor(width / 395))));
        rows = ceil(numel(active)/columns);
        for j = 1:numel(active)
            k = active(j);
            new_axes = ~isgraphics(axes_list(k));
            if new_axes
                axes_list(k) = uiaxes(plots, 'Tag', ['plot_' prefix '_' panels{k}]);
            end
            axes_list(k).Layout.Row = ceil(j/columns);
            axes_list(k).Layout.Column = mod(j-1,columns)+1;
            if new_axes, drawPanel(axes_list(k), panels{k}); end
        end
        plots.ColumnWidth = repmat({'1x'}, 1, columns);
        if rows > 1 && host.Position(4) < rows*230
            plots.RowHeight = repmat({230}, 1, rows);
        else
            plots.RowHeight = repmat({'1x'}, 1, rows);
        end
    end

    function redraw()
        for k = find(isgraphics(axes_list))
            drawPanel(axes_list(k), panels{k});
        end
    end
end
