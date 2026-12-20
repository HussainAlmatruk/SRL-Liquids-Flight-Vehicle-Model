function runInputEditTests()
% Exercise the input editor and saved-unit display without running either solver.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root);
fig = LiquidFlightVehicleUI();
cleanup = onCleanup(@() delete(fig));
C = getConstants();
P = getInputs('Scorpion', C, struct('prepress_source','bottle'));
[D, K] = uiInputDefinitions(P,C);

% Manual entry makes the burn-duration cell editable for this test.
settings = findall(fig,'Type','uiswitch');
solve = settings(strcmp({settings.Tooltip}, K(strcmp({K.field},'solve_burn_time')).note));
solve.Value = 'Off'; solve.ValueChangedFcn(solve,[]);
tables = findall(fig,'Tag','input_table');
owner = gobjects(size(D));
row = zeros(size(D));
for tbl = tables(:)'
    indices = tbl.UserData;
    if isempty(indices), continue; end
    owner(indices) = tbl;
    row(indices) = 1:numel(indices);
end
assert(all(isgraphics(owner)), 'An editable input has no table row.');
numeric_fields = 0; text_fields = 0;
for k = 1:numel(D)
    d = D(k); original = P.(d.field);
    before = displayed();
    if ischar(original)
        expected = before;
        for label = {'Test label A','Test label B'}
            expected{k} = label{1};
            edit(k,label{1});
            assert(isequal(displayed(),expected),'Unexpected change after editing %s.',d.field);
        end
        edit(k,original);
        text_fields = text_fields+1;
    else
        values = trialValues(original,d);
        for value = values
            draft = P; draft.(d.field) = value;
            enterNumber(k, value, draft);
            checkDisplay(k,draft,before);
        end
        accepted = displayed();
        edit(k,'invalid number');
        assert(isequal(displayed(),accepted), '%s accepted malformed numeric text.', d.field);
        invalid = unique([Inf, d.minimum-max(1,abs(d.minimum)), d.maximum+max(1,abs(d.maximum))]);
        if strcmp(d.field,'n_wall_bands')
            enterNumber(k,2.5,P);
            assert(isequal(displayed(),accepted),'Wall bands accepted a fractional count.');
        end
        for value = invalid
            enterNumber(k,value,P);
            assert(isequal(displayed(),accepted),'%s accepted an out-of-range value.',d.field);
        end
        enterNumber(k,original,P);
        numeric_fields = numeric_fields+1;
    end
    assert(isequal(displayed(),before), '%s did not restore its display.',d.field);
end
fprintf('Verified %d numeric and %d text fields, including unrelated table rows.\n', ...
    numeric_fields, text_fields);

    function values = displayed()
        values = cell(size(D));
        for table = tables(:)'
            indices = table.UserData;
            if isempty(indices), continue; end
            data = table.Data;
            values(indices) = data(:,2);
        end
    end

    function edit(k,text)
        target = owner(k);
        target.CellEditCallback(target,struct('Indices',[row(k) 2],'NewData',text));
    end

    function enterNumber(k,v,draft)
        display_value = (v + uiPressureOffset(D(k).field,draft))/D(k).scale;
        edit(k,sprintf('%.17g',display_value));
    end

    function checkDisplay(k,draft,before)
        expected = before;
        for j = 1:numel(D)
            field = D(j).field;
            offset = uiPressureOffset(field,draft);
            if j == k || offset ~= uiPressureOffset(field,P)
                expected{j} = sprintf('%.10g',(draft.(field)+offset)/D(j).scale);
            end
        end
        assert(isequal(displayed(),expected),'Unexpected table change after editing %s.',D(k).field);
    end
end

function values = trialValues(original,d)
seed = original;
if ~isfinite(seed), seed = 1; end
step = max(abs(seed)*0.1, 0.01*d.scale);
if strcmp(d.field,'n_wall_bands'), step = max(1,round(step)); end
low = max(d.minimum,seed-step);
high = min(d.maximum,seed+step);
if low == seed, low = min(d.maximum,seed+2*step); end
if high == seed, high = max(d.minimum,seed-2*step); end
values = sort([low,high]);
assert(values(1)<values(2),'Expected two trial values for %s.',d.field);
end
