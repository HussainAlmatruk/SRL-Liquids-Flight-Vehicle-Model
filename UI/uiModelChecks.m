function rows = uiModelChecks(R)
% Display the same comparisons made in runCase. These describe the saved run.
rows = {
    'Liftoff thrust / weight', R.S.twr_ratio, R.P.twr_minimum_ratio, '>=', 'ratio';
    'Counted stack length', R.S.l_stack_limited_m, R.P.l_stack_max_m, '<=', 'm';
    'Regulator lock-up vs shared MEOP', R.P.p_regulator_lockup_pa * R.C.PA_TO_PSI, ...
        R.P.p_meop_pa * R.C.PA_TO_PSI, '<=', 'psia'};
for i = 1:size(rows, 1)
    actual = rows{i, 2};
    limit = rows{i, 3};
    if ~isfinite(actual) || ~isfinite(limit)
        status = 'Unknown';
    elseif (strcmp(rows{i, 4}, '>=') && actual >= limit) || (strcmp(rows{i, 4}, '<=') && actual <= limit)
        status = 'Pass';
    else
        status = 'Fail';
    end
    rows{i, 2} = sprintf('%.5g %s', actual, rows{i, 5});
    rows{i, 3} = sprintf('%s %.5g %s', rows{i, 4}, limit, rows{i, 5});
    rows{i, 4} = status;
end
rows = rows(:, 1:4);
event_s = R.T.t_first_limit_s;
if isnan(event_s)
    event = 'Unavailable';  status = 'Unknown';
elseif isinf(event_s) && event_s > 0
    if R.T.ok
        event = 'No crossing';  status = 'Pass';
    else
        event = R.T.reason;  status = 'Fail';
    end
else
    event = sprintf('%.3g s', event_s);  status = 'Fail';
end
rows(end+1,:) = {'Design pressurization run', event, 'Complete without crossing', status};
end
