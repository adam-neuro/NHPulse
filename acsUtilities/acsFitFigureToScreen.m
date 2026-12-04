function acsFitFigureToScreen(fig)
% ACSFITFIGURE Contain the full figure window, including its decorations.
% One-time correction only. Users may subsequently resize or move freely.
    if ~isscalar(fig) || ~isgraphics(fig, 'figure'), return; end
    if strcmpi(fig.WindowStyle, 'docked'), return; end
    if isprop(fig, 'WindowState') && ~strcmpi(fig.WindowState, 'normal')
        return;
    end
    oldUnits = fig.Units;
    rootUnits = get(groot, 'Units');
    cleanup = onCleanup(@() finish(fig, oldUnits, rootUnits));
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
    % Hidden figures can acquire additional window chrome when first shown.
    hi = monitor(1:2) + monitor(3:4) - [40 150];
    sizePx = min(outer(3:4), max([1 1], hi-lo));
    origin = max(lo, min(outer(1:2), hi-sizePx));
    fitted = [origin sizePx];
    if any(abs(fitted-outer)>1)
        % OuterPosition is read-only for uifigure. Apply the measured window
        % correction to its writable client rectangle instead.
        fig.Position = fig.Position + (fitted-outer);
    end
end

function finish(fig, oldUnits, rootUnits)
    set(groot, 'Units', rootUnits);
    if isgraphics(fig, 'figure')
        fig.Units = oldUnits;
    end
end
