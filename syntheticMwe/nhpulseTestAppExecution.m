function report = nhpulseTestAppExecution(varargin)
% NHPULSETESTAPPEXECUTION Exercise app buttons through the fast dummy route.
% Set includeManufacturing=true to also export coarse-resolution test STLs.
    p=inputParser;
    addParameter(p,'includeManufacturing',false,@(x) islogical(x) && isscalar(x));
    addParameter(p,'showQc',false,@(x) islogical(x) && isscalar(x));
    addParameter(p,'includeGrowth',false,@(x) islogical(x) && isscalar(x));
    addParameter(p,'includeRestart',false,@(x) islogical(x) && isscalar(x));
    addParameter(p,'activeElectrodeCount',4,@(x) isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>=2&&x==round(x));
    addParameter(p,'screenshotFile','',@(x) ischar(x) || isstring(x));
    parse(p,varargin{:});
    root=tempname; mkdir(root);
    cleanup=onCleanup(@() rmdir(root,'s'));
    smoke=nhpulseRunSyntheticSmokeTest(root,'showFigures',false, ...
        'saveFigures',false,'verbose',false);
    context=nhpulseCreateProjectContext(root,'nhpulse-synthetic-smoke');
    scalpFile=fullfile(root,'printable.mat');
    copyfile(smoke.scalp.cacheFile,scalpFile);
    nhpulseRecordArtifact(root,context.runId,'printable-scalp', ...
        'nhpulse.scalpModel',scalpFile,'parentKeys',{'full-head-scalp'});
    nhpulseServiceSelectTarget(context,struct('anatomy','anatomy', ...
        'segmentation','segmentation'),struct('targetVoxel', ...
        smoke.synthetic.demoTargets.targetVoxel,'showFigures',false,'saveFigures',false));
    app=nhpulseApp(root,'visible','off','discoverLegacy','never','persistSession',false);
    windowCleanup=onCleanup(@() close(app.Figure));
    app.SetStageSettings('design',struct('includeImplants',false));
    quiet=struct('showFigures',false,'saveFigures',false,'force',true);
    config=quiet; config.gridSurfaceMaxFaces=200; config.railEdgeMarginMm=0;
    config.showFigures=p.Results.showQc;
    app.SetStageSettings('fitcheck',config); launch(app,'PLA fit check');
    if p.Results.showQc
        assert(app.Results.Count()>0);
        assert(strcmp(app.WorkspaceTabs.SelectedTab.Title,'Results'));
    end
    fit=nhpulseResolveArtifact(context,'fit-check-stl');
    assert(isfile(fit.path) && strcmp(app.ViewStageButton.Enable,'on'));
    [folder,stem]=fileparts(fit.path);
    replay=acsReplayCapMakerFitCheck(fullfile(folder,[stem(1:end-4) '_report.mat']), ...
        'showFigures',false,'verbose',false);
    assert(~isempty(replay.meshes));
    app.ViewStageButton.ButtonPushedFcn(app.ViewStageButton,[]);
    assert(app.Results.Count()>0);
    assert(isempty(getappdata(groot,'nhpulseDeferredQcContext')));
    % Exercise the nonempty implant path that originally failed struct assignment.
    theta=linspace(0,2*pi,25)';
    out=struct('name','test headpost','coordinateFrame','capMakerPrintMm', ...
        'keepoutBoundaryMm',[3*cos(theta),3*sin(theta),30*ones(size(theta))]);
    implantFile=fullfile(root,'headpostKeepout.mat'); save(implantFile,'out');
    nhpulseRecordArtifact(root,context.runId,'implant-keepout', ...
        'nhpulse.exclusion',implantFile,'parentKeys',{'printable-scalp'});
    nhpulseRecordArtifact(root,context.runId,'anatomical-exclusions', ...
        'nhpulse.exclusion',fullfile(root,'printable_earExclusions.mat'), ...
        'parentKeys',{'printable-scalp'});
    app.RefreshButton.ButtonPushedFcn(app.RefreshButton,[]);
    app.SetStageSettings('design',struct('includeImplants',true));
    launch(app,'PLA fit check');
    fit=nhpulseResolveArtifact(context,'fit-check-stl');
    assert(numel(fit.artifact.parents)==3);
    config=quiet; config.nElectrodes=8; config.showFigures=p.Results.showQc;
    app.SetStageSettings('layout',config); launch(app,'Candidate layout');
    nhpulseResolveArtifact(context,'candidate-layout');
    config=quiet; config.mode='dummy'; config.activeElectrodeCount=p.Results.activeElectrodeCount;
    for active=[0 1 2.5 9]
        invalid=config; invalid.activeElectrodeCount=active;
        app.SetStageSettings('modeling',invalid);
        rejected=false;
        try, launch(app,'Lead field and optimization');
        catch err, rejected=strcmp(err.identifier,'nhpulseModeling:InvalidActiveContactCount'); end
        assert(rejected,'An impossible active-contact request reached the solver.');
    end
    app.SetStageSettings('modeling',config); launch(app,'Lead field and optimization');
    first=nhpulseResolveArtifact(context,'final-lead-field');
    % Active count changes optimize the saved basis; they must not run GetDP
    % again. This also covers recovery from an optimization-only failure.
    for active=[2 3 5 7]
        activeConfig=config; activeConfig.activeElectrodeCount=active; activeConfig.force=false;
        app.SetStageSettings('modeling',activeConfig); launch(app,'Lead field and optimization');
        reused=nhpulseResolveArtifact(context,'final-lead-field');
        assert(strcmp(first.path,reused.path) && ...
            isequaln(first.artifact.contentFingerprint,reused.artifact.contentFingerprint));
        montage=nhpulseResolveArtifact(context,'optimized-montage');
        saved=acsLoadDataReport(montage.path); out=saved.out;
        assert(out.activeElectrodeCountRequested==active && out.activeElectrodeCountReturned==active);
        assert(abs(sum(out.currentsMa))<1e-10);
        assert(max(abs(out.currentsMa))<=out.maxCurrentPerElectrodeMa+1e-10);
        assert(sum(max(out.currentsMa,0))<=out.totalCurrentMa+1e-10);
        assert(sum(max(-out.currentsMa,0))<=out.totalCurrentMa+1e-10);
    end
    config.force=false; app.SetStageSettings('modeling',config);
    launch(app,'Lead field and optimization');
    second=nhpulseResolveArtifact(context,'final-lead-field');
    assert(strcmp(first.path,second.path));
    if p.Results.includeGrowth
        config=quiet; config.showFigures=p.Results.showQc;
        app.SetStageSettings('growth',config); launch(app,'Iterative candidate growth (optional)');
        grown=nhpulseResolveArtifact(context,'final-candidate-layout');
        value=acsLoadDataReport(grown.path); assert(numel(value.out.names)==12);
    end
    config=quiet; config.nEeg=4; config.showFigures=p.Results.showQc;
    app.SetStageSettings('combined',config); launch(app,'Final electrode layout');
    final=nhpulseResolveArtifact(context,'combined-layout');
    assert(strcmp(final.status,'current'));
    if p.Results.includeManufacturing
        config=quiet; config.railSurfaceMaxFaces=120; config.voxelSizeMm=1.5;
        config.retentionMode='auto';
        app.SetStageSettings('manufacturing',config); launch(app,'Manufacturing');
        bare=nhpulseResolveArtifact(context,'manufacturing-design');
        assert(~any(strcmp({bare.artifact.parents.artifactId},'retention-plan')), ...
            'Manufacturing without retention acquired a retention dependency.');
        missingPlanRejected=false;
        try
            nhpulseServiceBuildManufacturing(context, ...
                struct('layout','combined-layout','scalp','printable-scalp'), ...
                struct('retentionMode','required'));
        catch err
            missingPlanRejected=strcmp(err.identifier,'nhpulseServiceBuildManufacturing:RetentionRequired');
        end
        assert(missingPlanRejected);
        config=quiet; config.editMode='auto';
        if p.Results.showQc, config.editMode='never'; config.showFigures=true; config.saveFigures=true; end
        config.manufacturingOptions=struct('railSurfaceMaxFaces',120);
        app.SetStageSettings('retention',config); launch(app,'Velcro retention');
        assertNoLayoutReplay(app,'Velcro retention');
        nhpulseResolveArtifact(context,'retention-plan');
        config=quiet; config.railSurfaceMaxFaces=120; config.voxelSizeMm=1.5;
        config.showFigures=p.Results.showQc;
        app.SetStageSettings('manufacturing',config); launch(app,'Manufacturing');
        assertNoLayoutReplay(app,'Manufacturing');
        nhpulseResolveArtifact(context,'manufacturing-design');
        tpe=nhpulseResolveArtifact(context,'tpe-stl');
        pla=nhpulseResolveArtifact(context,'pla-stl');
        assert(isfile(tpe.path) && isfile(pla.path));
        assert(strcmp(app.ViewStageButton.Enable,'on'));
    end
    if p.Results.includeRestart
        % Replace a larger layout in place, without deleting any solver files.
        cfg=quiet; cfg.nElectrodes=4;
        app.SetStageSettings('layout',cfg); launch(app,'Candidate layout');
        smaller=nhpulseResolveArtifact(context,'candidate-layout');
        S=acsLoadDataReport(smaller.path); assert(numel(S.out.names)==4);
        if p.Results.includeGrowth
            old=nhpulseResolveArtifact(context,'final-candidate-layout','requireCurrent',false);
            assert(strcmp(old.status,'stale'));
        end
        cfg=quiet; cfg.mode='dummy'; cfg.activeElectrodeCount=4; cfg.force=false;
        app.SetStageSettings('modeling',cfg); launch(app,'Lead field and optimization');
        lf=nhpulseResolveArtifact(context,'final-lead-field');
        assert(any(strcmp({lf.artifact.parents.artifactId},'candidate-layout')), ...
            'The smaller rerun reused the old grown layout.');
        cfg=quiet; cfg.rounds=1; cfg.nNew=2; cfg.force=false;
        app.SetStageSettings('growth',cfg); launch(app,'Iterative candidate growth (optional)');
        final=nhpulseResolveArtifact(context,'final-candidate-layout');
        S=acsLoadDataReport(final.path); assert(numel(S.out.names)==6);
    end
    cancelTimer=timer('ExecutionMode','fixedSpacing','Period',0.1, ...
        'TimerFcn',@(~,~) cancelWhenRunning(app));
    timerCleanup=onCleanup(@() delete(cancelTimer));
    start(cancelTimer);
    index=find(startsWith(app.WorkflowList.Items,'PLA fit check  ['),1);
    app.WorkflowList.Value=app.WorkflowList.Items{index};
    app.WorkflowList.ValueChangedFcn(app.WorkflowList,[]);
    app.LaunchButton.ButtonPushedFcn(app.LaunchButton,[]);
    stop(cancelTimer); clear timerCleanup;
    assert(strcmp(app.Figure.UserData.operation.status,'cancelled'));
    assert(strcmp(app.LaunchButton.Enable,'on'));
    assert(isempty(getappdata(groot,'nhpulseOperationSink')));
    saved=nhpulseLastOperation(context);
    assert(strcmp(saved.status,'cancelled'));
    if ~isempty(p.Results.screenshotFile)
        app.WorkspaceTabs.SelectedTab=app.Activity.StatusLabel.Parent.Parent.Parent;
        drawnow;
        exportapp(app.Figure,char(p.Results.screenshotFile));
    end
    report=struct('passed',true);
    fprintf('Application execution buttons passed (dummy workflow).\n');
end

function assertNoLayoutReplay(app,stage)
    tabs=app.Results.TabGroup.Children;
    for i=1:numel(tabs)
        data=tabs(i).UserData;
        if isstruct(data) && isfield(data,'stage') && strcmp(data.stage,stage)
            assert(~strcmp(data.sourceName,'ROAST capMaker custom layout QC'), ...
                'Loading a saved layout replayed its old QC plot during manufacturing.');
        end
    end
end

function launch(app,name)
    index=find(startsWith(app.WorkflowList.Items,[name '  [']),1);
    assert(~isempty(index));
    app.WorkflowList.Value=app.WorkflowList.Items{index};
    app.WorkflowList.ValueChangedFcn(app.WorkflowList,[]);
    assert(strcmp(app.LaunchButton.Enable,'on'));
    app.LaunchButton.ButtonPushedFcn(app.LaunchButton,[]);
    assert(strcmp(app.Figure.UserData.operation.status,'completed'));
    assert(isfile(app.Figure.UserData.operation.journalFile));
end

function cancelWhenRunning(app)
    if isgraphics(app.Figure) && strcmp(app.Activity.CancelButton.Enable,'on')
        app.Activity.CancelButton.ButtonPushedFcn(app.Activity.CancelButton,[]);
    end
end
