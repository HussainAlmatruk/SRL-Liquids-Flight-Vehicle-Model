function [mach, cd] = loadAeroData(file_name)
%{
---------------------------------------------------------------------------
loadAeroData
  Reads a RASAero CSV export and returns drag coefficient versus Mach at
  0 deg angle of attack. Columns are found by their header names (Mach,
  Alpha, CD), so a re-export with a different column order still works.
  Rows are sorted by Mach and duplicate Mach values removed, so the flight
  model can interpolate safely.

  csvread is used (rather than readtable) so the same code runs in MATLAB
  and in GNU Octave, which the test suite uses.

Input:  file_name - [char] Full path of the CSV file
Output: mach, cd  - [column vectors] Mach number and drag coefficient
---------------------------------------------------------------------------
%}
fid = fopen(file_name, 'r');
if fid < 0
    error('FlightVehicle:MissingAeroData', 'Cannot open aerodynamic data file: %s', file_name);
end
header = strtrim(strsplit(fgetl(fid), ','));
fclose(fid);
col_mach  = find(strcmp(header, 'Mach'), 1);
col_alpha = find(strcmp(header, 'Alpha'), 1);
col_cd    = find(strcmp(header, 'CD'), 1);
if isempty(col_mach) || isempty(col_alpha) || isempty(col_cd)
    error('FlightVehicle:BadAeroData', 'Aero file needs Mach, Alpha and CD columns: %s', file_name);
end

data = csvread(file_name, 1, 0);                 % Skip the header row
rows = data(:, col_alpha) == 0;                  % 0 deg angle of attack only
[mach, order] = unique(data(rows, col_mach));    % Sorted, duplicates removed
cd_all = data(rows, col_cd);
cd = cd_all(order);
end
