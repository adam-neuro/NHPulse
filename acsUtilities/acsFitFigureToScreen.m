function acsFitFigureToScreen(fig)
% ACSFITFIGURE Contain the full figure window, including its decorations.
% Tracks later Position/Visible/WindowStyle changes without replacing GUI
% callbacks. Docked and maximized windows remain managed by MATLAB/the OS.
    if ~isscalar(fig) || ~isgraphics(fig, 'figure'), return; end
    key = 'acsScreenContainment';
    if ~isappdata(fig, key)
        state = struct('busy', false, 'listeners', {{}});
        setappdata(fig, key, state);
        events = {'LocationChanged', 'SizeChanged', ...
            'WindowStateChanged', 'FigureActivated'};
        metadata = metaclass(fig);
        % Some releases expose visibility as observable but not Position.
        for i = 1:numel(metadata.PropertyList)
            property = metadata.PropertyList(i);
            if strcmp(property.Name, 'Visible') && property.SetObservable
                state.listeners{end+1} = addlistener(fig, 'Visible', ...
                    'PostSet', @(~,~) fitWindow(fig, key));
            end
        end
        available = {metadata.EventList.Name};
        for i = 1:numel(events)
            if any(strcmp(events{i}, available))
                state.listeners{end+1} = addlistener(fig, events{i}, ...
                    @(~,~) fitWindow(fig, key));
            end
        end
        setappdata(fig, key, state);
    end
    fitWindow(fig, key);
end

function fitWindow(fig, key)
    if ~isgraphics(fig, 'figure'), return; end
    state = getappdata(fig, key);
    if state.busy || strcmpi(fig.WindowStyle, 'docked'), return; end
    if isprop(fig, 'WindowState') && ~strcmpi(fig.WindowState, 'normal')
        return;
    end
    state.busy = true;
    setappdata(fig, key, state);
    oldUnits = fig.Units;
    rootUnits = get(groot, 'Units');
    cleanup = onCleanup(@() finish(fig, key, oldUnits, rootUnits));
    fig.Units = 'pixels';
    set(groot, 'Units', 'pixels');
    monitors = get(groot, 'MonitorPositions');
    outer = fig.OuterPosition;
    overlaps = max(0, min(outer(1)+outer(3), monitors(:,1)+monitors(:,3)) ...
        - max(outer(1), monitors(:,1))) .* ...
        max(0, min(outer(2)+outer(4), monitors(:,2)+monitors(:,4)) ...
        - max(outer(2), monitors(:,2)));
    [area, index] = max(overlaps);
    if area == 0
        pointer = get(groot, 'PointerLocation');
        index = find(pointer(1)>=monitors(:,1) & ...
            pointer(1)<monitors(:,1)+monitors(:,3) & ...
            pointer(2)>=monitors(:,2) & ...
            pointer(2)<monitors(:,2)+monitors(:,4), 1);
        if isempty(index), index=1; end
    end
    monitor = monitors(index,:);
    lo = monitor(1:2) + [20 60];
    hi = monitor(1:2) + monitor(3:4) - [20 50];
    sizePx = min(outer(3:4), max([1 1], hi-lo));
    origin = max(lo, min(outer(1:2), hi-sizePx));
    fitted = [origin sizePx];
    if any(abs(fitted-outer)>1)
        % OuterPosition is read-only for uifigure. Apply the measured window
        % correction to its writable client rectangle instead.
        fig.Position = fig.Position + (fitted-outer);
    end
end

function finish(fig, key, oldUnits, rootUnits)
    set(groot, 'Units', rootUnits);
    if isgraphics(fig, 'figure')
        fig.Units = oldUnits;
        state = getappdata(fig, key);
        state.busy = false;
        setappdata(fig, key, state);
    end
end
