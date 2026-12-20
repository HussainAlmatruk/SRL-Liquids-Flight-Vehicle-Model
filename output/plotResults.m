function figs = plotResults(R, SENS, save_folder)
%{
---------------------------------------------------------------------------
plotResults
  Makes the report figures. Every individual plot is drawn by plotPanel.m
  (shared with the UI); this file only arranges them into figures.

    Figure 1  Pressurization, design burn (8 plots)
    Figure 2  What-if: tanks sized for t_burn_max_s, limits off (3 plots)
    Figure 3  Vehicle: stack to scale and mass breakdown
    Figure 4  Flight (5 plots)
    Figure 5  Sensitivity (only if SENS is given)

Inputs:
  R           - [struct] Result of runCase
  SENS        - [struct, optional] Result of runSensitivity ([] to skip)
  save_folder - [char, optional] If given, each figure is also saved there
                as <vehicle>_<name>.png
Output:
  figs - [struct] Figure handles
---------------------------------------------------------------------------
%}
if nargin < 2, SENS = []; end
if nargin < 3, save_folder = ''; end
if ~R.ok
    fprintf('No plots: %s\n', R.message);
    figs = struct();
    return
end

figs.pressurization = makeFigure('Pressurization (design burn)', [60 60 1300 1000]);
panels = {'bottle_pressure', 'tank_pressure', 'droop', 'flow', ...
          'temperatures', 'nitrogen_mass', 'heat', 'burn_limits'};
for k = 1:numel(panels)
    plotPanel(subplot(4, 2, k), panels{k}, R);
end

if ~isempty(R.T_whatif)
    figs.whatif = makeFigure('What-if: burning past the limits', [90 90 1000 900]);
    panels = {'whatif_pressure', 'whatif_droop', 'whatif_bottle'};
    for k = 1:numel(panels)
        plotPanel(subplot(3, 1, k), panels{k}, R);
    end
end

figs.vehicle = makeFigure('Vehicle stack and mass', [120 60 1200 900]);
plotPanel(subplot(1, 2, 1), 'stack', R);
plotPanel(subplot(1, 2, 2), 'mass_breakdown', R);

figs.flight = makeFigure('Flight', [150 90 1200 850]);
panels = {'altitude', 'velocity', 'acceleration', 'dynamic_pressure', 'mach'};
for k = 1:numel(panels)
    plotPanel(subplot(3, 2, k), panels{k}, R);
end

if ~isempty(SENS)
    figs.sensitivity = makeFigure('Sensitivity of the pressurant-limited burn', [180 120 1200 550]);
    plotPanel(subplot(1, 2, 1), 'sensitivity_tornado', R, SENS);
    plotPanel(subplot(1, 2, 2), 'sensitivity_h_sweep', R, SENS);
end

if ~isempty(save_folder)
    if ~exist(save_folder, 'dir'), mkdir(save_folder); end
    names = fieldnames(figs);
    for k = 1:numel(names)
        print(figs.(names{k}), fullfile(save_folder, sprintf('%s_%s.png', R.P.vehicle_name, names{k})), '-dpng', '-r120');
    end
end
end

function fig = makeFigure(name, position)
fig = figure('Name', name, 'NumberTitle', 'off', 'Position', position, 'Color', 'w');
end
