function runDashboardTests()
% Exercise dashboard controls and physical mouse gestures without running a solver.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root);
fig = LiquidFlightVehicleUI();
cleanup = onCleanup(@() delete(fig)); %#ok<NASGU>
fig.Position(3:4) = [1320 810];
lookup = @(tag) findall(fig,'Tag',tag);
tabs = lookup('result_tabs');
sets = {'overview',6; 'press',7; 'flight',5; 'sensitivity',2};
for i = 1:size(sets,1)
    prefix = sets{i,1};
    boxes = findall(fig,'-regexp','Tag',['^toggle_' prefix '_']);
    axes_list = findall(fig,'-regexp','Tag',['^plot_' prefix '_']);
    assert(numel(boxes)==sets{i,2} && all([boxes.Value]) && numel(axes_list)==numel(boxes), ...
        'The %s plots must all start visible.',prefix);
end
sens_tab = findall(tabs,'Title','Sensitivity');
assert(isempty(findall(sens_tab,'Type','uitabgroup')));
assert(ancestor(lookup('sensitivity_inputs'),'uitab')==sens_tab);
assert(ancestor(lookup('plot_sensitivity_sensitivity_tornado'),'uitab')==sens_tab);
tabs.SelectedTab = findall(tabs,'Title','Flight');
drawnow;
chart = lookup('toggle_flight_mach');
chart.Value = true;  chart.ValueChangedFcn(chart,[]);
assert(isscalar(lookup('plot_flight_mach')) && isscalar(lookup('plot_flight_altitude')));
chart.Value = false;  chart.ValueChangedFcn(chart,[]);
assert(isempty(lookup('plot_flight_mach')) && isscalar(lookup('plot_flight_altitude')));

tester = matlab.uitest.TestCase.forInteractiveUse;
for tag = {'main','flight','sensitivity'}
    if strcmp(tag{1},'sensitivity')
        tester.choose(tabs,sens_tab.Title);
    end
    drawnow;
    bar = lookup(['divider_' tag{1}]);
    pos = getpixelposition(bar,true);
    first = bar.UserData.first;
    dimension = 2 - bar.UserData.vertical;
    start = round(pos(1:2) + pos(3:4)/2);
    finish = start;  finish(dimension) = finish(dimension) + 70;
    before = first.Position(dimension+2);
    tester.drag(fig,start,finish);  drawnow;
    assert(abs(first.Position(dimension+2)-before)>25, ...
        '%s divider did not resize its panes (%.1f to %.1f).',tag{1},before,first.Position(dimension+2));
end

tabs.SelectedTab = findall(tabs,'Title','Mass');
name = lookup('mass_name'); name.Value = 'Test component';
mass = lookup('mass_value'); mass.Value = '2';
unit = lookup('mass_value_unit'); unit.Value = 'lb';
station = lookup('mass_station'); station.Value = '12';
unit = lookup('mass_station_unit'); unit.Value = 'in';
save_row = lookup('mass_add'); save_row.ButtonPushedFcn(save_row,[]);
tbl = lookup('mass_inventory');
assert(abs(tbl.Data{1,3} - 0.90718474)<1e-12 && abs(tbl.Data{1,4} - 0.3048)<1e-12);
tbl.CellSelectionCallback(tbl, struct('Indices',[1 1]));
mass.Value = '0'; station.Value = '';
save_row.ButtonPushedFcn(save_row,[]);
assert(size(tbl.Data,1)==1 && isequal(tbl.Data{1,3},0) && isempty(tbl.Data{1,4}));
fprintf('Passed VAPOR chart, divider and inventory form checks.\n');
end
