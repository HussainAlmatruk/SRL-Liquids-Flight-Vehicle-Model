function rows = validateMassInventory(rows)
% Each row holds a component, location, mass [kg], CG station [m], and source.
% Blank numeric entries mean unmeasured. A measured zero is a valid value.
assert(iscell(rows) && ismatrix(rows) && size(rows, 2) == 5, 'Expected five inventory columns.');
for i = 1:size(rows, 1)
    for j = [1 2 5]
        value = rows{i, j};
        if isempty(value), rows{i,j} = ''; continue, end
        assert(ischar(value) && (isrow(value) || isempty(value)), 'Component, location, and source must be text.');
    end
    for j = [3 4]
        value = rows{i, j};
        if isempty(value)
            rows{i, j} = [];
            continue
        end
        if ischar(value)
            value = str2double(value);
        end
        assert(isnumeric(value) && isscalar(value) && isreal(value) && isfinite(value), ...
               'Enter a finite number or leave the cell empty.');
        assert(j ~= 3 || value >= 0, 'Mass must be zero or greater.');
        rows{i, j} = value;
    end
end
end
