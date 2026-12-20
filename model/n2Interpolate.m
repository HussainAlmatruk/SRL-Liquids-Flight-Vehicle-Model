function z = n2Interpolate(x_grid, y_grid, Z, x, y, what)
%{
---------------------------------------------------------------------------
n2Interpolate
  Bilinear interpolation in a table whose grid is UNIFORM in both
  coordinates. Used by the nitrogen property lookups.

  Why a hand-written lookup instead of interp2:
    - The grids are uniform, so the cell index is found with one division
      instead of a search. This is fast and easy to check by hand.
    - It refuses to extrapolate. A point outside the table, or a cell that
      touches a state CoolProp could not evaluate (stored as NaN), stops
      the run with a clear message instead of returning a made-up number.

  Method (standard bilinear interpolation):
    1. Fractional grid position:  fx = (x - x1)/dx,  fy = (y - y1)/dy
    2. Cell index:                i = floor(fx), j = floor(fy)
    3. Weights inside the cell:   wx = fx - i,  wy = fy - j   (each 0..1)
    4. Blend the four corners:
         z = (1-wx)(1-wy) Z(i,j) + wx(1-wy) Z(i+1,j)
           + (1-wx) wy  Z(i,j+1) + wx wy  Z(i+1,j+1)

Inputs:
  x_grid, y_grid - [row vectors] Uniform grid coordinates (rows / columns of Z)
  Z              - [matrix]      Table values, size numel(x_grid) x numel(y_grid)
  x, y           - [scalars]     Point to evaluate
  what           - [char]        Name used in error messages

Output:
  z - [scalar] Interpolated value
---------------------------------------------------------------------------
%}

n_x = numel(x_grid);
n_y = numel(y_grid);
dx  = (x_grid(end) - x_grid(1)) / (n_x - 1);   % Uniform spacing in x
dy  = (y_grid(end) - y_grid(1)) / (n_y - 1);   % Uniform spacing in y

fx = (x - x_grid(1)) / dx;   % Fractional position, 0 at the first grid point
fy = (y - y_grid(1)) / dy;

% Allow a tiny tolerance at the edges for round-off, but never extrapolate.
edge_tol = 1e-9;
if ~isfinite(fx) || ~isfinite(fy) || fx < -edge_tol || fy < -edge_tol || ...
        fx > (n_x - 1) + edge_tol || fy > (n_y - 1) + edge_tol
    error('FlightVehicle:PropertyRange', ...
        'Nitrogen state outside the property table (%s). Check inputs or extend the table.', what);
end

i = min(max(floor(fx), 0), n_x - 2);   % 0-based cell index, kept inside the table
j = min(max(floor(fy), 0), n_y - 2);
wx = fx - i;                           % Weight toward the next grid point (0..1)
wy = fy - j;

% MATLAB indexing is 1-based, so add 1 to the 0-based cell index.
z11 = Z(i+1, j+1);  z21 = Z(i+2, j+1);
z12 = Z(i+1, j+2);  z22 = Z(i+2, j+2);
if any(isnan([z11, z21, z12, z22]))
    error('FlightVehicle:PropertyRange', ...
        'Nitrogen state is next to an invalid table point (%s), e.g. below the melting line.', what);
end

z = (1-wx)*(1-wy)*z11 + wx*(1-wy)*z21 + (1-wx)*wy*z12 + wx*wy*z22;

end
