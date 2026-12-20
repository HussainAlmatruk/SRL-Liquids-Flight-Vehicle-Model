function runViewTests()
% Synthetic checks for VAPOR presentation and case data. No model run required.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'UI'));
P.p_ambient_launch_pa = 100;  P.p_fill_ambient_pa = 200;
assert(uiPressureOffset('p_meop_gauge_pa', P) == 100);
assert(uiPressureOffset('p_regulator_lockup_gauge_pa', P) == 100);
assert(uiPressureOffset('p_storage_gauge_pa', P) == 200);
assert(uiPressureOffset('dp_tank_margin_pa', P) == 0);

rows = validateMassInventory({'Part', 'Shelf', [], 0, 'Unmeasured'; 'Tag', '', 0, -1, ''});
assert(isempty(rows{1,3}) && isequal(rows{2,3}, 0));
for invalid = {-1, NaN, Inf, 'text', [1 2]}
    rows{1,3} = invalid{1};
    rejected = false;
    try
        validateMassInventory(rows);
    catch
        rejected = true;
    end
    assert(rejected, 'Inventory accepted an invalid mass.');
end

R.C.PA_TO_PSI = 1;
R.P = struct('twr_minimum_ratio', 1, 'l_stack_max_m', 1, 'p_regulator_lockup_pa', 1, 'p_meop_pa', 1);
R.S.l_stack_limited_m = 1;
R.T = struct('t_first_limit_s', Inf, 'ok', true, 'reason', '');
values = {0.5,'Fail'; 1,'Pass'; 1.5,'Pass'; NaN,'Unknown'};
for i = 1:size(values,1)
    R.S.twr_ratio = values{i,1};
    checks = uiModelChecks(R);
    assert(strcmp(checks{1,4}, values{i,2}));
    assert(all(strcmp(checks(2:end,4), 'Pass')));
end
R.T.ok = false;  R.T.reason = 'Incomplete fixture';
checks = uiModelChecks(R);  assert(strcmp(checks{end,4}, 'Fail'));
R.T.t_first_limit_s = NaN;
checks = uiModelChecks(R);  assert(strcmp(checks{end,4}, 'Unknown'));
R.T.t_first_limit_s = 1;
checks = uiModelChecks(R);  assert(strcmp(checks{end,4}, 'Fail'));
fprintf('Passed VAPOR checks for pressure references, inventory validation and result statuses.\n');
end
