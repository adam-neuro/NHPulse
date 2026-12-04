function report = nhpulseTestFigurePlacement()
% NHPULSETESTFIGUREPLACEMENT Check launch placement and free user resizing.
    oldDefault = get(groot, 'DefaultFigureCreateFcn');
    fig = acsFigure('Visible','off','Units','pixels', ...
        'Position',[-10000 10000 4000 3000]);
    cleanup = onCleanup(@() delete(fig));
    assertContained(fig);
    fig.Visible = 'on';
    drawnow;
    assertContained(fig);
    assert(~isappdata(fig,'acsScreenContainment'), ...
        'Launch fitting installed persistent enforcement.');
    fig.Position = [80 80 700 400];
    requested = fig.Position;
    drawnow;
    assert(isequal(fig.Position,requested),'User position was overridden.');
    acsFigure(fig);
    assert(isequal(fig.Position,requested),'Selecting a figure refitted it.');
    fig.Units = 'normalized';
    acsFitFigureToScreen(fig);
    assert(strcmp(fig.Units,'normalized'));
    fig.Visible = 'off';
    assert(isequal(oldDefault,get(groot,'DefaultFigureCreateFcn')));

    app = acsUiFigure('Visible','off','Position',[-10000 10000 3000 2000]);
    appCleanup = onCleanup(@() delete(app));
    assertContained(app);
    report = struct('passed',true);
    fprintf('NHPulse figure placement tests passed.\n');
end

function assertContained(fig)
    drawnow;
    fig.Units = 'pixels';
    oldUnits = get(groot,'Units');
    cleanup = onCleanup(@() set(groot,'Units',oldUnits));
    set(groot,'Units','pixels');
    monitors = get(groot,'MonitorPositions');
    % Web-based uifigures report window geometry asynchronously.
    started = tic;
    while true
        drawnow;
        pos = fig.OuterPosition;
        fits = pos(1)>=monitors(:,1) & pos(2)>=monitors(:,2) & ...
            pos(1)+pos(3)<=monitors(:,1)+monitors(:,3)+1 & ...
            pos(2)+pos(4)<=monitors(:,2)+monitors(:,4)+1;
        if any(fits), return; end
        if toc(started)>3, break; end
        pause(0.05);
    end
    error('nhpulseTestFigurePlacement:OutsideDisplay', ...
        'Figure is not contained: %s.', mat2str(pos));
end
