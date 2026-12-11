function data=acsLoadDataReport(file,varargin)
% ACSLOADDATAREPORT Load trusted report data without reviving saved figures.
% Older reports may contain serialized graphics. Hide them synchronously while
% loading, strip graphics from returned structures, and delete only new figures.
    before=findall(groot,'Type','figure');
    defaultVisible=get(groot,'DefaultFigureVisible');
    [~,token]=fileparts(tempname); key=['acsDataLoad_' token];
    setappdata(groot,key,{});
    listener=addlistener(groot,'ObjectChildAdded',@(~,event) hideNew(event.Child,key));
    guard=onCleanup(@() finish(listener,key,before,defaultVisible));
    set(groot,'DefaultFigureVisible','off');
    data=load(file,varargin{:});
    % Graphics restoration can finish on the next event flush, after LOAD
    % returns. Keep the visibility guard alive until those objects settle.
    drawnow nocallbacks;
    data=stripGraphics(data);
    drawnow nocallbacks;
    clear guard;
end
function hideNew(fig,key)
    if ~isgraphics(fig,'figure'), return; end
    listeners=getappdata(groot,key);
    listeners{end+1}=addlistener(fig,'Visible','PostSet',@(~,~) hide(fig));
    setappdata(groot,key,listeners);
    hide(fig);
end
function hide(fig)
    if isgraphics(fig,'figure') && strcmp(fig.Visible,'on'), fig.Visible='off'; end
end
function value=stripGraphics(value)
    if isa(value,'matlab.graphics.Graphics')
        value=[];
    elseif isstruct(value)
        names=fieldnames(value);
        for i=1:numel(value)
            for j=1:numel(names), value(i).(names{j})=stripGraphics(value(i).(names{j})); end
        end
    elseif iscell(value)
        for i=1:numel(value), value{i}=stripGraphics(value{i}); end
    elseif istable(value)||istimetable(value)
        for name=value.Properties.VariableNames
            value.(name{1})=stripGraphics(value.(name{1}));
        end
        value.Properties.UserData=stripGraphics(value.Properties.UserData);
    end
end
function finish(listener,key,before,defaultVisible)
    delete(listener);
    listeners=getappdata(groot,key);
    for i=1:numel(listeners), if isvalid(listeners{i}), delete(listeners{i}); end; end
    rmappdata(groot,key);
    figures=findall(groot,'Type','figure'); figures=figures(~ismember(figures,before));
    delete(figures);
    set(groot,'DefaultFigureVisible',defaultVisible);
end
