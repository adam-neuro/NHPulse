function report=nhpulseTestCleanupSavedFigures()
% Cleanup metadata inspection must never replay serialized layout QC windows.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    project=fullfile(root,'project'); mkdir(project);
    figureSource=acsFigure('Name','ROAST capMaker custom layout QC','Visible','on');
    figureSource.WindowStyle='docked';
    plot(1:5);
    out=struct('figure',figureSource,'nested',{{figureSource}});
    outToSave=out; qcFigure=figureSource;
    file=fullfile(project,'retention.mat'); save(file,'out','outToSave','qcFigure','-v7.3');
    delete(figureSource);
    m=nhpulseCreateManifest(project,'No plot replay','runId','plots');
    m=nhpulseRegisterArtifact(m,'extension.report',file,'artifactId','retention'); nhpulseSaveManifest(m);
    baseline=findall(groot,'Type','figure');
    audit=nhpulseAuditStorage(project,'verbose',false);
    plan=nhpulsePlanCleanup(audit,'indices',1);
    assert(isempty(plan.blockedReasons),strjoin(plan.blockedReasons,newline));
    assertNoNewFigures();
    entry=nhpulseQuarantine(plan,'confirm',true); assertNoNewFigures();
    nhpulseRestoreQuarantine(entry.folder,'confirm',true); assertNoNewFigures();
    report=struct('passed',true);
    disp('Cleanup saved-QC figure suppression self-test: PASS');
    function assertNoNewFigures()
        drawnow; pause(0.05); drawnow;
        assert(isequal(sort(findall(groot,'Type','figure')),sort(baseline)), ...
            'Cleanup inspection/execution revived saved layout QC windows.');
    end
end
