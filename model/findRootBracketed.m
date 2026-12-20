function [x, n_evals] = findRootBracketed(f, a, b, fa, fb, x_tol)
%{
---------------------------------------------------------------------------
findRootBracketed
  Finds x in [a, b] with f(x) = 0, given f(a) and f(b) of opposite sign.
  Used for the two small root-finding problems solved every timestep (the
  ullage inflow and the regulator outlet pressure).

  Method: the Illinois variant of regula falsi (false position).
    - Each new guess is where the straight line between the two bracket
      ends crosses zero:  x = b - f(b) * (b - a) / (f(b) - f(a))
    - The bracket always keeps a sign change, so the method cannot
      diverge (unlike Newton or secant).
    - If the same end is kept twice in a row, its function value is
      halved. This "Illinois" fix stops plain regula falsi from creeping
      slowly toward the root from one side.
  It needs about 4-8 function evaluations here, versus ~40 for bisection,
  and has much less overhead than fzero in GNU Octave.
  Reference: Dowell & Jarratt (1971), BIT 11, 168-174; any numerical
  methods text, e.g. Burden & Faires, Numerical Analysis, sec. 2.3.

Inputs:
  f      - function handle, f(x) -> scalar
  a, b   - bracket ends; fa = f(a), fb = f(b) must have opposite signs (or be 0)
  x_tol  - stop when the bracket is narrower than this (absolute)

Outputs:
  x       - root estimate
  n_evals - number of function evaluations used
---------------------------------------------------------------------------
%}
n_evals = 0;
if fa == 0, x = a; return; end
if fb == 0, x = b; return; end
if sign(fa) == sign(fb)
    error('FlightVehicle:RootBracket', 'findRootBracketed: f(a) and f(b) have the same sign.');
end
side = 0;                       % Which end was kept last (-1 = a, +1 = b)
x = b;
for k = 1:100
    x = b - fb * (b - a) / (fb - fa);   % False-position step
    fx = f(x);
    n_evals = n_evals + 1;
    if fx == 0 || abs(b - a) < x_tol
        return
    end
    if sign(fx) == sign(fb)
        b = x;  fb = fx;        % Root lies between a and x
        if side == +1, fa = fa / 2; end   % Kept end a twice: Illinois halving
        side = +1;
    else
        a = x;  fa = fx;        % Root lies between x and b
        if side == -1, fb = fb / 2; end
        side = -1;
    end
    if abs(b - a) < x_tol
        x = (a + b) / 2;
        return
    end
end
end
