%{
---------------------------------------------------------------------------
CU Sounding Rocket Lab - Liquid Propulsion Team
Liquid Flight Vehicle Model (tank sizing, pressurization, mass, flight)

Description:
This script runs the whole vehicle model for one vehicle file and reports
the results. Student-team educational model for preliminary design and
ground-test support; it is NOT a flight-certification tool.

Read the model in this order (each file starts with a description of its
equations and assumptions):
  model/runCase.m                 the whole calculation, in order:
    getInputs -> deriveInputs     typed inputs (Vehicles/), then every derived input
    n2Load                        nitrogen property model (real-gas table or ideal gas)
    solveBurnTime                 longest burn meeting TWR, length and gas limits
      sizeVehicle                 propellant, tanks, bottle, stack, mass for one burn
      simulatePressurization      bottle -> regulator -> both ullages, time-stepped
    simulateFlight                1-D flight to apogee and back
  output/displayResults.m         printed report
  output/plotResults.m            figures (each plot drawn by output/plotPanel.m)
  output/writeResults.m           spreadsheet
  model/runSensitivity.m          optional: which thermal inputs matter

To change an input, open LiquidFlightVehicleUI or edit Vehicles/Scorpion.m.
To check the model, run tests/runModelTests.m.

No MATLAB toolboxes are needed. The model also runs in GNU Octave (the
tests use Octave); the UI and the .xlsx output need MATLAB.

Authors: Hussain Almatruk, Jonathan Forte
Last Updated: 11/26/2026
---------------------------------------------------------------------------
%}

%% 0.0 - SETUP
clear; clc; close all;
model_root = fileparts(mfilename('fullpath'));
addpath(fullfile(model_root, 'model'));
addpath(fullfile(model_root, 'output'));
addpath(fullfile(model_root, 'Vehicles'));
addpath(fullfile(model_root, 'Regulators'));

%% 1.0 - SELECT THE CASE
% 'Scorpion' - the flight vehicle with the full physics
% 'Sandbox'  - same vehicle with textbook physics (ideal gas, perfect
%              regulator, no wall heat) for hand checks and comparisons
vehicle_name = 'Scorpion';

% Session edits without touching the vehicle file, e.g.
%   overrides.p_regulator_lockup_gauge_pa = 600 * 6894.757;
overrides = struct();

run_sensitivity_study = false;   % true - also run the sensitivity study (slow: ~16 extra runs)

%% 2.0 - RUN THE MODEL
progress = @(message) fprintf('  %s\n', message);
R = runCase(vehicle_name, overrides, progress);

SENS = [];
if R.ok && (run_sensitivity_study || R.P.run_sensitivity)
    SENS = runSensitivity(R, progress);
end

%% 3.0 - OUTPUTS
displayResults(R);

output_folder = fullfile(model_root, 'Outputs');
if R.P.writedata
    plotResults(R, SENS, output_folder);
    file_name = writeResults(R, SENS, output_folder);
    fprintf('Results written to %s\n', file_name);
else
    plotResults(R, SENS);
end
