function SENS = runSensitivity(R, progress)
%{
---------------------------------------------------------------------------
runSensitivity
  How much the pressurant-limited burn depends on the uncertain thermal
  inputs. Two studies:

  1. ONE-AT-A-TIME (tornado chart)
     Each row of P.sensitivity_inputs = {field, low, high} is set to its
     low value, then its high value, with everything else at baseline.

  2. h SWEEP
     All four ullage heat-transfer coefficients (LOX wall, LOX surface,
     Jet-A wall, Jet-A surface) are multiplied together by each value in
     P.h_sweep_multipliers. This shows the overall effect of "how much heat
     does the ullage gas exchange" without choosing which surface matters.

  WHAT IS MEASURED (fast estimate, one run per case)
     Tanks are sized for P.t_burn_max_s and simulated with limits on; the
     result is the time the first limit is crossed. This is the same quick
     estimate solveBurnTime starts from: it lands within a few hundredths
     of a second of the full search (10.34 s vs 10.31 s for Scorpion), far
     smaller than the spreads being studied, at about 1/8 of the cost.
     Also recorded: nitrogen used and the LOX collapse factor at that time.
     TWR and length limits do not depend on these inputs and are not re-run.

Inputs:  R - [struct] Result of runCase (uses R.P, R.C, R.G)
         progress - [function handle, optional]
Output:  SENS - [struct]
           baseline_s          - [s] Estimate at baseline inputs
           field, label        - [cell] Input names (one per row)
           low, high           - [vector] Values tried
           t_low_s, t_high_s   - [s] Estimate at the low/high value
           h_multipliers, t_h_sweep_s, m_used_h_sweep_kg, cf_lox_h_sweep
---------------------------------------------------------------------------
%}
if nargin < 2 || isempty(progress), progress = @(msg) []; end
P = R.P;  C = R.C;  G = R.G;

progress('Sensitivity: baseline');
[SENS.baseline_s, base] = gasEstimate(P, C, G);
SENS.baseline_m_used_kg = base.m_used_kg;

%% 1. One at a time
rows = P.sensitivity_inputs;
n = size(rows, 1);
SENS.field = rows(:,1);
SENS.label = cellfun(@readableName, rows(:,1), 'UniformOutput', false);
SENS.low = cell2mat(rows(:,2));  SENS.high = cell2mat(rows(:,3));
SENS.baseline_value = cellfun(@(f) P.(f), rows(:,1));
SENS.t_low_s = NaN(n,1);  SENS.t_high_s = NaN(n,1);
for k = 1:n
    f = rows{k,1};
    if ~isfield(P, f)
        error('FlightVehicle:UnknownInput', 'Unknown sensitivity input: %s', f);
    end
    progress(sprintf('Sensitivity: %s (%d of %d)', f, k, n));
    P_k = P;  P_k.(f) = rows{k,2};  SENS.t_low_s(k)  = gasEstimate(P_k, C, G);
    P_k = P;  P_k.(f) = rows{k,3};  SENS.t_high_s(k) = gasEstimate(P_k, C, G);
end

%% 2. Sweep all ullage h together
h_fields = {'h_ullage_wall_ox_wm2k', 'h_ullage_surface_ox_wm2k', ...
            'h_ullage_wall_fuel_wm2k', 'h_ullage_surface_fuel_wm2k'};
SENS.h_fields = h_fields;
SENS.h_multipliers = P.h_sweep_multipliers(:);
m = numel(SENS.h_multipliers);
SENS.t_h_sweep_s = NaN(m,1);  SENS.m_used_h_sweep_kg = NaN(m,1);  SENS.cf_lox_h_sweep = NaN(m,1);
for k = 1:m
    progress(sprintf('Sensitivity: h x %.2f', SENS.h_multipliers(k)));
    P_k = P;
    for j = 1:numel(h_fields)
        P_k.(h_fields{j}) = P.(h_fields{j}) * SENS.h_multipliers(k);
    end
    [SENS.t_h_sweep_s(k), out] = gasEstimate(P_k, C, G);
    SENS.m_used_h_sweep_kg(k) = out.m_used_kg;
    SENS.cf_lox_h_sweep(k)    = out.cf_lox;
end
progress('Sensitivity done');
end

% =========================================================================
function [t_s, out] = gasEstimate(P, C, G)
% Tanks sized at the cap, limits on: time of the first limit (or the cap).
P.t_burn_s = P.t_burn_max_s;
S = sizeVehicle(P, C, G);
T = simulatePressurization(S, P, C, G);
t_s = min(T.t_first_limit_s, P.t_burn_max_s);
out.m_used_kg = T.summary.m_used_kg;
out.cf_lox    = T.summary.collapse_factor(1);
end

function label = readableName(field)
% Short labels for the chart axis.
switch field
    case 'h_ullage_wall_ox_wm2k',        label = 'h LOX ullage wall';
    case 'h_ullage_surface_ox_wm2k',     label = 'h LOX liquid surface';
    case 'h_ullage_wall_fuel_wm2k',      label = 'h Jet-A ullage wall';
    case 'h_ullage_surface_fuel_wm2k',   label = 'h Jet-A liquid surface';
    case 'T_ullage_start_ox_k',          label = 'LOX ullage start temp';
    case 'lox_gas_dissolution_fraction', label = 'N2 dissolved in LOX';
    case 'h_wall_pressurant_wm2k',       label = 'h bottle wall';
    otherwise,                           label = strrep(field, '_', ' ');
end
end
