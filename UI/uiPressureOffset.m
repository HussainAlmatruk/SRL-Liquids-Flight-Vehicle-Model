function offset_pa = uiPressureOffset(field, inputs)
% Gauge fields in existing case files retain their original reference.
% Add the offset to display absolute Pa, subtract it when accepting an edit.
switch field
    case {'p_meop_gauge_pa', 'p_regulator_lockup_gauge_pa'}
        offset_pa = inputs.p_ambient_launch_pa;
    case 'p_storage_gauge_pa'
        offset_pa = inputs.p_fill_ambient_pa;
    otherwise
        offset_pa = 0;
end
end
