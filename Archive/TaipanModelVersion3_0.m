% Archived entry point. The active model is LiquidFlightVehicle.m in the
% repository root; select the heritage Taipan configuration in that script.
% Resolve the parent folder so this launcher also works from Archive/.
run(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'LiquidFlightVehicle.m'));
