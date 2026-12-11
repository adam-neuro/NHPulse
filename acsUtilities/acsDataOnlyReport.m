function value=acsDataOnlyReport(value)
% ACSDATAONLYREPORT Remove live graphics/UI state before persisting reports.
% Scientific arrays, triangulations, transforms, filenames and other data are
% preserved. Call on the copy being saved; keep live figures in returned output.
    className=class(value);
    if isa(value,'matlab.graphics.Graphics')||startsWith(className,'matlab.ui.')|| ...
            isa(value,'event.listener')||isa(value,'timer')
        value=[];
    elseif isstruct(value)
        names=fieldnames(value);
        for i=1:numel(value)
            for j=1:numel(names), value(i).(names{j})=acsDataOnlyReport(value(i).(names{j})); end
        end
    elseif iscell(value)
        for i=1:numel(value), value{i}=acsDataOnlyReport(value{i}); end
    elseif istable(value)||istimetable(value)
        for name=value.Properties.VariableNames
            value.(name{1})=acsDataOnlyReport(value.(name{1}));
        end
        value.Properties.UserData=acsDataOnlyReport(value.Properties.UserData);
    end
end
