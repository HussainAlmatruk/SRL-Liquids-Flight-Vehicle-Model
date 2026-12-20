function P = getInputs(vehicle_name, C, overrides)
%{
---------------------------------------------------------------------------
getInputs
  Loads the vehicle input file selected in the main script (or the UI),
  applies any session edits, and then calculates every derived input in
  one place (deriveInputs.m).

  Order matters: edits are applied to the TYPED inputs first, and only then
  are derived values (absolute pressures, thrust, required tank pressures,
  bottle area, ...) calculated. That way an edit in the UI always flows
  through to every value that depends on it.

Input:
  vehicle_name - [char]   Vehicle file in Vehicles/ (e.g. 'Scorpion', 'Sandbox')
  C            - [struct] Constants from getConstants()
  overrides    - [struct, optional] Session edits {field: value}, used by
                 the UI. Unknown field names are rejected.

Output:
  P - [struct] Typed inputs plus derived values, ready for runCase
---------------------------------------------------------------------------
%}

% --- 1. Typed inputs from Vehicles/<vehicle_name>.m ---
P = feval(vehicle_name, C);
P.vehicle_name = vehicle_name;

% --- 2. Session edits (UI) ---
if nargin >= 3 && ~isempty(overrides) && ~isempty(fieldnames(overrides))
    names = fieldnames(overrides);
    for i = 1:numel(names)
        if ~isfield(P, names{i})
            error('FlightVehicle:UnknownInput', 'Unknown input: %s', names{i});
        end
        P.(names{i}) = overrides.(names{i});
    end
end

% --- 3. Everything calculated from the typed inputs ---
P = deriveInputs(P, C);

end
