function S = stackLayout(S, P)
%{
---------------------------------------------------------------------------
stackLayout
  Lists every vehicle section from the bottom up, with its length and its
  bottom/top position, and checks the transport length requirement.

  Sections (bottom to top): engine, engine bay, LOX tank, LOX-Jet-A gap,
  Jet-A tank, Jet-A-N2 gap, N2 bottle, avionics bay, recovery bay, nose cone.
  Tank lengths come from tankGeometry / the bottle spec sheet; the others
  are inputs. P.stack_sections_in_limit names the sections that count
  toward P.l_stack_max_m (the team reading: everything up to the nose cone).

Output fields:
  S.stack            - [struct] section (cell), length_m, bottom_m, top_m,
                       in_limit (column vectors, bottom to top)
  S.l_stack_limited_m - [m] Sum of the sections that count toward the limit
  S.l_vehicle_total_m - [m] Whole vehicle length
---------------------------------------------------------------------------
%}
names = {'Engine'; 'Engine bay'; 'LOX tank'; 'LOX-Jet-A gap'; 'Jet-A tank'; ...
         'Jet-A-N2 gap'; 'N2 bottle'; 'Avionics bay'; 'Recovery bay'; 'Nose cone'};
lengths_m = [P.l_engine_m; P.gap_engine_lox_m; S.ox.l_total_m; P.gap_lox_fuel_m; ...
             S.fuel.l_total_m; P.gap_fuel_pres_m; S.bottle.l_total_m; ...
             P.l_avionics_bay_m; P.l_recovery_bay_m; P.l_nose_cone_m];
top_m    = cumsum(lengths_m);
bottom_m = top_m - lengths_m;
in_limit = ismember(names, P.stack_sections_in_limit);

unknown = setdiff(P.stack_sections_in_limit, names);
if ~isempty(unknown)
    error('FlightVehicle:UnknownStackSection', 'Unknown stack section in stack_sections_in_limit: %s', unknown{1});
end

S.stack.section  = names;
S.stack.length_m = lengths_m;
S.stack.bottom_m = bottom_m;
S.stack.top_m    = top_m;
S.stack.in_limit = in_limit;
S.l_stack_limited_m = sum(lengths_m(in_limit));   % [m]
S.l_vehicle_total_m = top_m(end);                 % [m]
end
