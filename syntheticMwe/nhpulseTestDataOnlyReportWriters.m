function report=nhpulseTestDataOnlyReportWriters()
% New saved reports must be safe with ordinary LOAD, not just guarded LOAD.
    root=tempname; mkdir(root); folderCleanup=onCleanup(@() rmdir(root,'s'));
    baseline=findall(groot,'Type','figure');
    windowCleanup=onCleanup(@() closeNewFigures(baseline));
    fig=acsFigure('Visible','on','Name','Report writer fixture');
    ax=axes(fig); plot(ax,1:4);
    TR=triangulation([1 2 3],[0 0 0;1 0 0;0 1 0]);
    value=struct('figure',fig,'nested',{{struct('axes',ax,'coordinate',[1 2 3])}}, ...
        'mesh',TR,'qcFile','existing_qc.png','table',table({fig},'VariableNames',{'ui'}));
    value.table.Properties.UserData=fig;
    clean=acsDataOnlyReport(value);
    assert(isempty(clean.figure)&&isempty(clean.nested{1}.axes));
    assert(isempty(clean.table.ui{1})&&isempty(clean.table.Properties.UserData));
    assert(isequal(clean.mesh.Points,TR.Points)&&strcmp(clean.qcFile,'existing_qc.png'));
    assert(isgraphics(fig)&&isgraphics(ax),'Sanitizing a saved copy destroyed the live caller UI.');
    out=clean; save(fullfile(root,'data-only.mat'),'out','-v7.3');
    checkPlainLoad(fullfile(root,'data-only.mat'));
    % Exercise the real public layout/scalp/smoke writers with QC enabled.
    smoke=nhpulseRunSyntheticSmokeTest(fullfile(root,'smoke'), ...
        'showFigures',true,'saveFigures',false,'verbose',false);
    assert(~isempty(findall(groot,'Type','figure','Name','ROAST capMaker custom layout QC')));
    checkPlainLoad(smoke.layout.reportMat);
    checkPlainLoad(smoke.reportFile);
    nested=struct('diagnosticState',{{fig,struct('axes',ax)}});
    layout=acsMakeRoastCapMakerLayout(smoke.synthetic, ...
        'surfaceSource','roastLabels','nElectrodes',4, ...
        'targetOptions',nested,'outputFile',fullfile(root,'candidate_layout'), ...
        'forceLayout',true,'showFigures',false,'saveFigures',false,'verbose',false);
    assert(isgraphics(layout.targetOptions.diagnosticState{1}), ...
        'Report sanitation mutated the live returned options.');
    checkPlainLoad(layout.reportMat);
    saved=load(layout.reportMat,'out');
    assert(isempty(saved.out.targetOptions.diagnosticState{1})&& ...
        isempty(saved.out.targetOptions.diagnosticState{2}.axes), ...
        'The real layout writer retained nested graphics in saved options.');
    report=struct('passed',true);
    disp('Recursive data-only report and public layout writer self-test: PASS');
end
function checkPlainLoad(file)
    before=findall(groot,'Type','figure');
    created=0;
    listener=addlistener(groot,'ObjectChildAdded',@rejectFigure); guard=onCleanup(@() delete(listener));
    data=load(file); %#ok<NASGU>
    drawnow;
    assert(isequal(sort(findall(groot,'Type','figure')),sort(before)), ...
        'A newly written report revived graphics with ordinary LOAD.');
    assert(created==0,'Loading a newly written data report constructed a figure.');
    clear guard;
    function rejectFigure(~,event)
        if isgraphics(event.Child,'figure'), created=created+1; end
    end
end
function closeNewFigures(before)
    figures=findall(groot,'Type','figure'); delete(figures(~ismember(figures,before)));
end
