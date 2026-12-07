function report = nhpulseTestWorkflowPanelSizing()
% NHPULSETESTWORKFLOWPANELSIZING Keep stage navigation usable in short windows.
    root = tempname; mkdir(root);
    cleanup = onCleanup(@() rmdir(root,'s'));
    app = nhpulseApp(root,'visible','on','discoverLegacy','never','persistSession',false);
    figureCleanup = onCleanup(@() close(app.Figure));
    heights = [760 560 440 360];
    descriptionHeights = zeros(size(heights));
    for i = 1:numel(heights)
        app.Figure.Position = [100 100 1000 heights(i)];
        drawnow; pause(0.3);
        grid = app.WorkflowList.Parent;
        panel = grid.Parent;
        panel.SizeChangedFcn(panel,[]);
        drawnow;
        assert(app.WorkflowList.Position(4) >= 84);
        assert(grid.RowHeight{6} >= 84);
        assert(strcmp(grid.Scrollable,'on'));
        descriptionHeights(i) = grid.RowHeight{7};
    end
    assert(descriptionHeights(end) < descriptionHeights(1),mat2str(descriptionHeights));
    report = struct('passed',true);
    fprintf('Workflow panel sizing checks passed.\n');
end
