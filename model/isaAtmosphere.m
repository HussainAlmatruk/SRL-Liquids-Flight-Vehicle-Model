function [T_K, a_ms, p_pa, rho_kgm3] = isaAtmosphere(h_asl_m)
%{
---------------------------------------------------------------------------
isaAtmosphere
  International Standard Atmosphere (ISA / U.S. Standard Atmosphere 1976)
  from sea level to 47 km. Replaces atmosisa, which needs the Aerospace
  Toolbox; this file needs nothing extra and also runs in GNU Octave.

  The atmosphere is a stack of layers, each with a constant temperature
  gradient L = dT/dh:

     layer   base altitude h_b [m]   base temperature T_b [K]   L [K/m]
       0            0                     288.15               -0.0065
       1        11000                     216.65                0
       2        20000                     216.65               +0.0010
       3        32000                     228.65               +0.0028

  Within a layer (hydrostatic balance dp/dh = -rho*g0 with p = rho*R*T):
     T = T_b + L*(h - h_b)
     L ~= 0:  p = p_b * (T / T_b)^(-g0 / (R*L))
     L  = 0:  p = p_b * exp(-g0*(h - h_b) / (R*T_b))
  Then  rho = p / (R*T)  and the speed of sound  a = sqrt(gamma*R*T).
  Base pressures p_b come from applying the same formulas layer by layer
  from sea level (101325 Pa).

  Constants: R = 287.05287 J/(kg*K) (dry air), gamma = 1.4, g0 = 9.80665.
  Altitudes are geopotential (the difference from geometric altitude is
  under 0.2% below 10 km). Below 0 m the sea-level layer is extended; above
  47 km the value at 47 km is returned (well above any apogee here).

  Reference: U.S. Standard Atmosphere, 1976 (NOAA/NASA/USAF), Table 4.

Input:   h_asl_m - [m] Altitude above sea level (scalar or array)
Outputs: T_K, a_ms, p_pa, rho_kgm3 - same size as h_asl_m
---------------------------------------------------------------------------
%}
R_air  = 287.05287;   % [J/(kg*K)]
gamma  = 1.4;         % [unitless]
g0     = 9.80665;     % [m/s^2]

h_base = [0, 11000, 20000, 32000, 47000];   % [m] Layer bases (last = top of model)
L      = [-0.0065, 0, 0.0010, 0.0028];       % [K/m] Gradient in each layer

% Base temperature and pressure of each layer. They never change, so they
% are computed on the first call and kept (persistent) for speed: the
% flight simulation calls this function tens of thousands of times.
persistent T_base p_base
if isempty(T_base)
    T_base = zeros(1,4);  p_base = zeros(1,4);
    T_base(1) = 288.15;   p_base(1) = 101325;
    for j = 1:3
        [T_base(j+1), p_base(j+1)] = withinLayer(h_base(j+1), h_base(j), T_base(j), p_base(j), L(j), R_air, g0);
    end
end

h = min(h_asl_m, h_base(end));                % Clamp above the model top
T_K = zeros(size(h));  p_pa = zeros(size(h));
for k = 1:numel(h)
    % Layer index: count how many layer bases are at or below h (at least 1)
    j = max(1, (h(k) >= h_base(2)) + (h(k) >= h_base(3)) + (h(k) >= h_base(4)) + 1);
    [T_K(k), p_pa(k)] = withinLayer(h(k), h_base(j), T_base(j), p_base(j), L(j), R_air, g0);
end
rho_kgm3 = p_pa ./ (R_air * T_K);
a_ms     = sqrt(gamma * R_air * T_K);
end

function [T, p] = withinLayer(h, h_b, T_b, p_b, L, R_air, g0)
T = T_b + L * (h - h_b);
if L == 0
    p = p_b * exp(-g0 * (h - h_b) / (R_air * T_b));
else
    p = p_b * (T / T_b) ^ (-g0 / (R_air * L));
end
end
