function [first, second] = uiSplitPane(parent, direction, share, minimums, tag)
% Two grid-managed panes with a draggable divider. Both keep their share on resize.
vertical = strcmp(direction, 'columns');
shape = [3 1];
if vertical, shape = [1 3]; end
grid = uigridlayout(parent, shape, 'Padding', [0 0 0 0], ...
    'ColumnSpacing', 0, 'RowSpacing', 0);
first = uipanel(grid, 'BorderType', 'none');
if vertical
    grip = '|';  hint = 'Drag left or right to resize';
else
    grip = '···';  hint = 'Drag up or down to resize';
end
bar = uilabel(grid, 'Text', grip, 'HorizontalAlignment', 'center', ...
    'FontColor', [0.37 0.46 0.49], 'BackgroundColor', [0.84 0.88 0.89], ...
    'FontSize', 9, 'Tag', ['divider_' tag], 'Tooltip', hint);
second = uipanel(grid, 'BorderType', 'none');
if vertical
    first.Layout.Column = 1;  bar.Layout.Column = 2;  second.Layout.Column = 3;
else
    first.Layout.Row = 1;  bar.Layout.Row = 2;  second.Layout.Row = 3;
end
bar.UserData = struct('vertical', vertical, 'minimums', minimums, 'first', first);
setShare(bar, share);
fig = ancestor(grid, 'figure');
if isempty(fig.WindowButtonDownFcn), fig.WindowButtonDownFcn = @beginDrag; end
end

function beginDrag(fig, event)
bar = fig.CurrentObject;
if isprop(event, 'HitObject') && ~isempty(event.HitObject), bar = event.HitObject; end
if isempty(bar) || ~startsWith(bar.Tag, 'divider_'), return; end
data = bar.UserData;
if data.vertical
    dimension = 1;  sign = 1;  fig.Pointer = 'left';
else
    dimension = 2;  sign = -1;  fig.Pointer = 'top';
end
origin = fig.CurrentPoint(dimension);
first_px = data.first.Position(dimension+2);
fig.WindowButtonMotionFcn = @drag;
fig.WindowButtonUpFcn = @finish;
    function drag(~, ~)
        available = bar.Parent.Position(dimension+2) - 10;
        if available <= 0, return; end
        % If the window is very small, relax both minimums proportionally.
        limits = data.minimums * min(1, available / sum(data.minimums));
        pixels = first_px + sign * (fig.CurrentPoint(dimension) - origin);
        pixels = max(limits(1), min(available - limits(2), pixels));
        setShare(bar, pixels / available);
    end
    function finish(~, ~)
        fig.WindowButtonMotionFcn = [];
        fig.WindowButtonUpFcn = [];
        fig.Pointer = 'arrow';
    end
end

function setShare(bar, share)
weight = max(1, min(999, round(1000 * share)));
sizes = {sprintf('%dx', weight), 10, sprintf('%dx', 1000-weight)};
if bar.UserData.vertical
    bar.Parent.ColumnWidth = sizes;
    bar.Parent.RowHeight = {'1x'};
else
    bar.Parent.RowHeight = sizes;
    bar.Parent.ColumnWidth = {'1x'};
end
end
