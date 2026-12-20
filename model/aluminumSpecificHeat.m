function cp_jkgk = aluminumSpecificHeat(T_K)
%{
---------------------------------------------------------------------------
aluminumSpecificHeat
  Specific heat of 6061-T6 aluminum versus temperature, used for the
  thermal mass of the propellant-tank wall bands.

  Source: NIST Cryogenic Material Properties, 6061-T6 Aluminum,
  https://trc.nist.gov/cryogenics/materials/6061%20Aluminum/6061_T6Aluminum_rev.htm
    log10(cp) = a + b*x + c*x^2 + ... + i*x^8,   x = log10(T [K])
    Range 4-300 K, curve-fit error 5% relative to the data.
  Values from this fit: 90 K -> 433 J/(kg K), 150 K -> 713, 293 K -> 943.
  (Handbook room-temperature values are ~896; the 5% fit error covers it.)

  Above 300 K the fit is not valid, so the value is held at its 300 K
  value (the tank walls never get much warmer than ambient).

Input:
  T_K - [K] Temperature (scalar or array)

Output:
  cp_jkgk - [J/(kg*K)] Specific heat
---------------------------------------------------------------------------
%}
coeffs = [46.6467, -314.292, 866.662, -1298.3, 1162.27, ...
          -637.795, 210.351, -38.3094, 2.96344];   % a..i from NIST
T_used = min(max(T_K, 4), 300);   % Stay inside the fit's valid range
x = log10(T_used);
log10_cp = zeros(size(x));
for k = 1:numel(coeffs)
    log10_cp = log10_cp + coeffs(k) * x.^(k - 1);
end
cp_jkgk = 10.^log10_cp;
end
