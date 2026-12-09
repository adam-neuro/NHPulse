function data=acsLoadDataReport(file,varargin)
% ACSLOADDATAREPORT Load trusted report data without reviving saved figures.
% Older reports may contain serialized graphics. Hide them synchronously while
% loading, strip graphics from returned structures, and delete only new figures.
    before=findall(groot,'Type','figure');
    [~,token]=fileparts(tempname); key=['acsDataLoad_' token];
    setappdata(groot,key,{});
    listener=addlistener(groot,'ObjectChildAdded',@(~,event) hideNew(event.Child,key));
    guard=onCleanup(@() finish(listener,key,before));
    data=load(file,varargin{:});
    data=stripGraphics(data);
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
    end
end
function finish(listener,key,before)
    delete(listener);
    listeners=getappdata(groot,key);
    for i=1:numel(listeners), if isvalid(listeners{i}), delete(listeners{i}); end; end
    rmappdata(groot,key);
    figures=findall(groot,'Type','figure'); figures=figures(~ismember(figures,before));
    delete(figures);
end
