function report=nhpulseTestDeferredQcFigures()
% NHPULSETESTDEFERREDQCFIGURES Check invisible QC creation and safe fallback.
    owner=acsUiFigure('Name','QC collection test','Visible','off');
    ownerCleanup=onCleanup(@() closeIfValid(owner));
    results=nhpulseResultsPanel(owner);
    baseline=findall(groot,'Type','figure');
    defaultVisibility=get(groot,'DefaultFigureVisible');
    guard=nhpulseDeferQcFigures();
    qc=acsQcFigure('Name','Deferred tiled QC','Visible','on');
    qcCleanup=onCleanup(@() closeIfValid(qc));
    assert(strcmp(qc.Visible,'off'),'QC flashed before collection.');
    assert(isequal(get(groot,'DefaultFigureVisible'),defaultVisibility));
    layout=tiledlayout(qc,1,2); title(layout,'Hidden QC');
    a=nexttile(layout); plot(a,1:4);
    b=nexttile(layout); imagesc(b,magic(4)); colorbar(b);
    fallback=acsQcFigure('Name','Unsupported QC','Visible','on');
    fallbackCleanup=onCleanup(@() closeIfValid(fallback));
    axes('Parent',fallback); uicontrol(fallback,'String','Done');
    tool=acsFigure('Name','Selection tool','Visible','on');
    toolCleanup=onCleanup(@() closeIfValid(tool));
    uicontrol(tool,'String','Done');
    assert(strcmp(tool.Visible,'on'),'A selection tool was hidden.');
    hidden=acsQcFigure('Name','Explicitly hidden','Visible','off');
    hiddenCleanup=onCleanup(@() closeIfValid(hidden));
    captured=results.CaptureNewFigures(baseline,struct('stage','Test','runId','test'));
    assert(captured.captured==1 && ~isgraphics(qc));
    axesList=findall(results.TabGroup,'Type','axes');
    positions=sortrows(vertcat(axesList.Position),1);
    assert(positions(2,1)>positions(1,1)+0.7*positions(1,3));
    assert(strcmp(fallback.Visible,'off'));
    clear guard;
    assert(isempty(getappdata(groot,'nhpulseDeferredQcContext')));
    assert(strcmp(fallback.Visible,'on'),'Uncollected QC was left inaccessible.');
    assert(strcmp(hidden.Visible,'off'),'An intentionally hidden figure was shown.');
    standalone=acsQcFigure('Visible','on');
    standaloneCleanup=onCleanup(@() closeIfValid(standalone));
    assert(strcmp(standalone.Visible,'on'),'Command-line QC visibility changed.');
    report=struct('passed',true);
    fprintf('Deferred QC creation and fallback checks passed.\n');
end
function closeIfValid(fig)
    if isgraphics(fig), delete(fig); end
end
