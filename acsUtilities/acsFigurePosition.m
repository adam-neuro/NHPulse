function pos = acsFigurePosition(preferredSize, monitor)
% ACSFIGUREPOSITION Fit a figure's pixel Position within one display.
% Uses the monitor under the pointer. Optional monitor=[x y width height]
% supports explicit display selection and deterministic placement tests.
% Space above/below the client area is reserved for window chrome/taskbars.

    validateattributes(preferredSize, {'numeric'}, ...
        {'vector','numel',2,'finite','positive'});
    if nargin < 2
        oldUnits = get(groot, 'Units');
        restoreUnits = onCleanup(@() set(groot, 'Units', oldUnits));
        set(groot, 'Units', 'pixels');
        monitors = get(groot, 'MonitorPositions');
        pointer = get(groot, 'PointerLocation');
        inside = pointer(1) >= monitors(:,1) & ...
            pointer(1) < monitors(:,1)+monitors(:,3) & ...
            pointer(2) >= monitors(:,2) & ...
            pointer(2) < monitors(:,2)+monitors(:,4);
        index = find(inside, 1);
        if isempty(index), index = 1; end
        monitor = monitors(index,:);
    end
    validateattributes(monitor, {'numeric'}, ...
        {'vector','numel',4,'finite'});
    assert(all(monitor(3:4)>0), 'Monitor dimensions must be positive.');
    monitor = double(monitor(:)');
    available = max([1 1], monitor(3:4) - [80 180]);
    sz = min(double(preferredSize(:)'), available);
    origin = monitor(1:2) + (monitor(3:4)-sz)/2;
    % Bias the client rectangle downward to leave extra room for top chrome.
    origin(2) = max(monitor(2), origin(2)-20);
    pos = floor([origin sz]);
end
