function data=acsLoadDataReport(file,varargin)
% ACSLOADDATAREPORT Load trusted report data without reviving saved figures.
% Older reports may contain serialized graphics. Hide them synchronously while
% loading, strip graphics from returned structures, and delete only new figures.
    before=findall(groot,'Type','figure');
    defaultVisible=get(groot,'DefaultFigureVisible');
    defaultStyle=get(groot,'DefaultFigureWindowStyle');
    [~,token]=fileparts(tempname); key=['acsDataLoad_' token];
    setappdata(groot,key,{});
    listener=addlistener(groot,'ObjectChildAdded',@(~,event) hideNew(event.Child,key));
    guard=onCleanup(@() finish(listener,key,before,defaultVisible,defaultStyle));
    set(groot,'DefaultFigureVisible','off');
    set(groot,'DefaultFigureWindowStyle','normal');
    data=load(file,varargin{:});
    % Some restored figures are not fully initialized at ObjectChildAdded.
    % Attach the guards again once LOAD has completed their construction.
    created=findall(groot,'Type','figure'); created=created(~ismember(created,before));
    for fig=reshape(created,1,[]), hideNew(fig,key); end
    % Restoring docked figures queues UI callbacks after LOAD returns. A
    % no-callback flush defers those until after the guard, reviving QC tabs.
    % Drain them while new figures are still forced hidden and undocked.
    drawnow;
    data=acsDataOnlyReport(data);
    drawnow;
    clear guard;
end
function hideNew(fig,key)
    if ~isgraphics(fig,'figure'), return; end
    listeners=getappdata(groot,key);
    listeners{end+1}=addlistener(fig,'Visible','PostSet',@(~,~) hide(fig));
    listeners{end+1}=addlistener(fig,'WindowStyle','PostSet',@(~,~) hide(fig));
    setappdata(groot,key,listeners);
    hide(fig);
end
function hide(fig)
    if isgraphics(fig,'figure')
        if ~strcmp(fig.WindowStyle,'normal'), fig.WindowStyle='normal'; end
        if strcmp(fig.Visible,'on'), fig.Visible='off'; end
    end
end
function finish(listener,key,before,defaultVisible,defaultStyle)
    restore=onCleanup(@() restoreDefaults(defaultVisible,defaultStyle));
    figures=findall(groot,'Type','figure'); figures=figures(~ismember(figures,before));
    % Do not execute obsolete saved UI teardown callbacks during inspection.
    for fig=reshape(figures,1,[])
        callbacks=findall(fig,'-property','DeleteFcn'); set(callbacks,'DeleteFcn',[]);
        delete(fig);
    end
    drawnow;
    delete(listener);
    listeners=getappdata(groot,key);
    for i=1:numel(listeners), if isvalid(listeners{i}), delete(listeners{i}); end; end
    rmappdata(groot,key);
end
function restoreDefaults(visible,style)
    set(groot,'DefaultFigureVisible',visible,'DefaultFigureWindowStyle',style);
end
