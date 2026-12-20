function R = runUIModel(vehicle_name, edits, progress)
%{
---------------------------------------------------------------------------
runUIModel
  The ONLY connection between the UI and the model. It checks the edits
  against the UI catalogue and then calls model/runCase.m, exactly as the
  main script does, so the UI can never compute something different.

  Can be called without the UI:
      R = runUIModel('Scorpion', struct('p_regulator_lockup_gauge_pa', 600*6894.757));

Inputs:
  vehicle_name - 'Scorpion' or 'Sandbox'
  edits        - [struct] Session edits {field: value in SI units}
  progress     - [function handle, optional] progress(message)
Output:
  R - runCase result plus: completed_at (text), log (cell of messages)
---------------------------------------------------------------------------
%}
if nargin < 2, edits = struct(); end
if nargin < 3 || isempty(progress), progress = @(message) []; end
ui_folder  = fileparts(mfilename('fullpath'));
model_root = fileparts(ui_folder);
addpath(ui_folder, fullfile(model_root, 'model'), fullfile(model_root, 'output'), ...
        fullfile(model_root, 'Vehicles'), fullfile(model_root, 'Regulators'));
assert(ismember(vehicle_name, {'Scorpion', 'Sandbox'}), 'Choose Scorpion or Sandbox.');

C = getConstants();
defaults = getInputs(vehicle_name, C);
uiInputDefinitions(defaults, C, edits);          % Validate before running

log_lines = {};
    function report(message)
        log_lines{end+1, 1} = sprintf('%s  %s', datestr(now, 'HH:MM:SS'), message);
        progress(message);
    end

R = runCase(vehicle_name, edits, @report);
R.completed_at = datestr(now, 'yyyy-mm-dd HH:MM:SS');
R.log = log_lines;
end
