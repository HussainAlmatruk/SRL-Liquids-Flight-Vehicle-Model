function P = Sandbox(C)
%{
---------------------------------------------------------------------------
Sandbox
  A second vehicle case for checking that the model makes sense. It starts
  from every Scorpion input and then switches the physics to the simplest
  "textbook" settings, so results can be checked by hand and compared with
  the full model:

    - Ideal-gas nitrogen (p = rho R T, constant cp and cv)
    - Perfect regulator (outlet stays at lock-up; no droop)
    - No heat exchange with the tank walls, no gas lost into the LOX
    - Ullages start at the liquid temperature (like the old V3 model)

  Use it to play with numbers: change one input here (or in the UI), run,
  and see whether the answer moves the way physics says it should. For
  example, doubling the bottle volume should roughly double the usable
  gas; lowering the lock-up pressure should lengthen the burn.

  Switching a setting back to Scorpion's value (e.g. P.gas_model = 'real')
  shows how much that one physical effect changes the answer.

Input:
  C - [struct] Constants from getConstants()

Output:
  P - [struct] Inputs, same fields as Scorpion
---------------------------------------------------------------------------
%}

P = Scorpion(C);                      % Start from the real vehicle
P.vehicle_title = 'Sandbox (textbook physics, for checks)';

P.gas_model              = 'ideal';   % Ideal-gas nitrogen
P.regulator_model        = 'ideal';   % Perfect regulator, outlet = lock-up
P.p_regulator_margin_pa  = 0;         % Burn ends when the bottle reaches the outlet pressure
P.include_tank_wall_heat = false;     % No wall heat exchange
P.lox_gas_dissolution_fraction = 0;   % No gas lost into the LOX
P.T_ullage_start_ox_k    = P.ox_temp_k;    % Old V3 start: ullage at liquid temperature
P.T_ullage_start_fuel_k  = P.fuel_temp_k;
P.h_ullage_surface_ox_wm2k   = 100;   % Old V3 value
P.h_ullage_surface_fuel_wm2k = 100;   % Old V3 value
P.run_past_limit_for_plots   = false;

end
