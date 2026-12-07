function nhpulseRestoreAppFocus(appFigure, previousFigures)
% NHPULSERESTOREAPPFOCUS Return to the app after a launched tool closes.
% Retained preview windows stay in front until the user closes them.
    if ~isgraphics(appFigure,'figure') || ~strcmp(appFigure.Visible,'on'), return; end
    current=findall(groot,'Type','figure');
    children=current(~ismember(current,previousFigures) & current~=appFigure);
    visible=false;
    for i=1:numel(children)
        child=children(i);
        visible=visible || strcmp(child.Visible,'on');
        if ~isappdata(child,'nhpulseAppFocusListener')
            listener=addlistener(child,'ObjectBeingDestroyed',@(~,~) scheduleFocus(appFigure));
            setappdata(child,'nhpulseAppFocusListener',listener);
        end
    end
    if ~visible, scheduleFocus(appFigure); end
end

function scheduleFocus(appFigure)
    if ~isgraphics(appFigure,'figure') || ~strcmp(appFigure.Visible,'on'), return; end
    % Defer until the window manager has finished closing the child window.
    task=timer('ExecutionMode','singleShot','StartDelay',0.15, ...
        'Tag','nhpulseReturnAppFocus', ...
        'TimerFcn',@(~,~) raiseApp(appFigure),'StopFcn',@(t,~) delete(t));
    start(task);
end

function raiseApp(appFigure)
    if isgraphics(appFigure,'figure') && strcmp(appFigure.Visible,'on')
        figure(appFigure);
    end
end
