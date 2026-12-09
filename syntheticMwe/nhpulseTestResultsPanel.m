function report=nhpulseTestResultsPanel(varargin)
% NHPULSETESTRESULTSPANEL Check plots, provenance, popout, and tool isolation.
    p=inputParser; addParameter(p,'screenshotFile','',@(x) ischar(x) || isstring(x));
    parse(p,varargin{:});
    root=tempname; mkdir(root);
    cleanup=onCleanup(@() rmdir(root,'s'));
    app=nhpulseApp(root,'visible','on','persistSession',false,'discoverLegacy','never');
    windowCleanup=onCleanup(@() closeIfValid(app.Figure));
    source=acsFigure('Name','QC surfaces and map','Visible','off');
    sourceCleanup=onCleanup(@() closeIfValid(source));
    ax=subplot(1,2,1,'Parent',source);
    patch(ax,'Vertices',[0 0 0;1 0 0;0 1 1],'Faces',[1 2 3], ...
        'FaceColor',[0.2 0.8 0.6],'DisplayName','Scalp');
    view(ax,35,25); axis(ax,'equal'); legend(ax,'show');
    camera=ax.CameraPosition;
    ax2=subplot(1,2,2,'Parent',source);
    imagesc(ax2,magic(8)); colorbar(ax2);
    annotation(source,'textbox',[0.1 0.92 0.8 0.06],'String','QC summary','EdgeColor','none');
    metadata=struct('runId','test-run','subjectId','test-subject','stage','Scalp QC');
    [tab,reason]=app.Results.AddFigure(source,metadata);
    assert(~isempty(tab),reason);
    assert(~isgraphics(source) && app.Results.Count()==1);
    assert(strcmp(tab.UserData.runId,'test-run'));
    axesList=findall(tab,'Type','axes');
    assert(numel(axesList)==2);
    assert(numel(findall(tab,'Type','legend'))==1);
    assert(numel(findall(tab,'Type','colorbar'))==1);
    assert(numel(findall(tab,'Type','textboxshape'))==1,'QC annotation was not preserved.');
    patchAx=ancestor(findall(tab,'Type','patch'),'axes');
    assert(norm(patchAx.CameraPosition-camera)<1e-9);
    if ~isempty(p.Results.screenshotFile)
        workspace=app.WorkspaceTabs.Children;
        index=find(strcmp({workspace.Title},'Results'),1);
        app.WorkspaceTabs.SelectedTab=workspace(index);
        drawnow; pause(1);
        exportapp(app.Figure,p.Results.screenshotFile);
    end
    popped=app.Results.Popout();
    poppedCleanup=onCleanup(@() closeIfValid(popped));
    assert(numel(findall(popped,'Type','axes'))==2);
    baseline=findall(groot,'Type','figure');
    tool=acsFigure('Name','Selection tool','Visible','off');
    toolCleanup=onCleanup(@() closeIfValid(tool));
    axes('Parent',tool); uicontrol(tool,'Style','pushbutton','String','Done');
    qc=acsFigure('Name','New QC','Visible','off'); axes('Parent',qc); plot(1:5);
    qcCleanup=onCleanup(@() closeIfValid(qc));
    result=app.Results.CaptureNewFigures(baseline,metadata);
    assert(result.captured==1 && result.keptSeparate==1);
    assert(isgraphics(tool) && ~isgraphics(qc));
    count=app.Results.Count();
    replacement=acsFigure('Name','New QC','Visible','off');
    axes('Parent',replacement); plot(1:10);
    app.Results.AddFigure(replacement,metadata);
    assert(app.Results.Count()==count,'A rerun duplicated a named result tab.');
    tiled=acsFigure('Name','Tiled QC','Visible','on');
    tiledCleanup=onCleanup(@() closeIfValid(tiled));
    layout=tiledlayout(tiled,1,2); title(layout,'Tiled summary');
    firstAxes=nexttile(layout); plot(firstAxes,1:4,'DisplayName','Signal'); legend(firstAxes,'show');
    secondAxes=nexttile(layout); imagesc(secondAxes,magic(4)); colorbar(secondAxes);
    drawnow;
    [tiledTab,reason]=app.Results.AddFigure(tiled,metadata);
    assert(~isempty(tiledTab),reason);
    tileAxes=findall(tiledTab,'Type','axes');
    assert(numel(tileAxes)==2);
    assert(numel(findall(tiledTab,'Type','colorbar'))==1,'Tiled colorbar was lost.');
    assert(numel(findall(tiledTab,'Type','legend'))==1,'Tiled legend was lost.');
    positions=vertcat(tileAxes.Position);
    positions=sortrows(positions,1);
    assert(positions(2,1)>positions(1,1)+0.7*positions(1,3), ...
        'Tiled axes overlapped when flattened into a result tab.');
    if ~isempty(p.Results.screenshotFile)
        drawnow; pause(1); exportapp(app.Figure,p.Results.screenshotFile);
    end
    tiledWindow=app.Results.Popout();
    tiledWindowCleanup=onCleanup(@() closeIfValid(tiledWindow));
    assert(numel(findall(tiledWindow,'Type','colorbar'))==1);
    assert(numel(findall(tiledWindow,'Type','legend'))==1);
    legacyTitle=acsQcFigure('Name','Subplot title QC','Visible','off');
    axes('Parent',legacyTitle); plot(1:4); sgtitle(legacyTitle,'Synthetic anatomy subplot title');
    [titleTab,reason]=app.Results.AddFigure(legacyTitle,metadata);
    assert(~isempty(titleTab),reason);
    labels=findall(titleTab,'Type','textboxshape');
    assert(any(arrayfun(@(x) isequal(x.String,'Synthetic anatomy subplot title'),labels)));
    app.Results.Clear();
    assert(app.Results.Count()==0 && isgraphics(popped));
    report=struct('passed',true);
    fprintf('Tabbed QC results checks passed.\n');
end
function closeIfValid(fig)
    if isgraphics(fig), delete(fig); end
end
