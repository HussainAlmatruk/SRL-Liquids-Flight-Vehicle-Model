function [p_req_ox_pa, p_req_fuel_pa, budget] = feedPressureBudget(P, C)
%{
---------------------------------------------------------------------------
feedPressureBudget
  Required tank pressure for each propellant, working backwards from the
  chamber:

     p_tank,req = p_c + k_inj * dp_inj + dp_feed + dp_margin

  where
     p_c       chamber pressure (absolute)
     dp_inj    injector pressure drop at design flow
     k_inj     injector uncertainty factor. If the injector's discharge
               coefficient is 10% lower than designed, the same flow needs
               (1/0.9)^2 = 1.235 times the drop (dp ~ mdot^2 / Cd^2).
     dp_feed   line, valve and fitting losses between tank and injector
     dp_margin allowance for line-model and sensor error

  The regulator must hold the tanks at or above the HIGHER of the two
  (one regulator feeds both tanks; the LOX side trims its extra pressure
  with an orifice plate). The burn is stopped if either tank falls below
  its own required pressure.

  Limitation: losses are fixed numbers at design flow; they do not change
  with flow or temperature during the burn.

Input:  P - [struct] Inputs (dp_* fields, p_chamber_pa);  C - [struct] Constants
Output: p_req_ox_pa, p_req_fuel_pa - [Pa abs] Required tank pressures
        budget - [struct] Line-by-line budget in psi for display:
                 budget.term (cell), budget.lox_psi, budget.fuel_psi (vectors)
---------------------------------------------------------------------------
%}
k = P.injector_dp_uncertainty_factor;
p_req_ox_pa   = P.p_chamber_pa + k*P.dp_injector_ox_pa   + P.dp_feed_ox_pa   + P.dp_tank_margin_pa;
p_req_fuel_pa = P.p_chamber_pa + k*P.dp_injector_fuel_pa + P.dp_feed_fuel_pa + P.dp_tank_margin_pa;

to_psi = C.PA_TO_PSI;
budget.term = {'Chamber pressure (psia)'; 'Injector drop x uncertainty (psi)'; ...
               'Feed losses (psi)'; 'Margin (psi)'; 'Required tank pressure (psia)'};
budget.lox_psi  = [P.p_chamber_pa; k*P.dp_injector_ox_pa;   P.dp_feed_ox_pa;   P.dp_tank_margin_pa; p_req_ox_pa]   * to_psi;
budget.fuel_psi = [P.p_chamber_pa; k*P.dp_injector_fuel_pa; P.dp_feed_fuel_pa; P.dp_tank_margin_pa; p_req_fuel_pa] * to_psi;
end
