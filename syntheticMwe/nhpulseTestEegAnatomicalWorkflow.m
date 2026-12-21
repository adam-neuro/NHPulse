function report=nhpulseTestEegAnatomicalWorkflow(varargin)
% Exercise actual synthetic NIfTI/layout writers and the EEG-only app action.
    p=inputParser; addParameter(p,'screenshotFile','',@(x) ischar(x)||isstring(x)); parse(p,varargin{:});
    root=tempname; mkdir(root); cleaner=onCleanup(@() rmdir(root,'s'));
    smoke=nhpulseRunSyntheticSmokeTest(root,'showFigures',false,'saveFigures',false,'verbose',false);
    context=nhpulseCreateProjectContext(root,'nhpulse-synthetic-smoke');
    printable=fullfile(root,'printable.mat'); copyfile(smoke.scalp.cacheFile,printable);
    nhpulseRecordArtifact(root,context.runId,'printable-scalp','nhpulse.scalpModel',printable, ...
        'parentKeys',{'full-head-scalp'});
    landmarks=smoke.synthetic.modelFiducials;
    selected=nhpulseServiceDefineFiducials(context,struct('scalp','full-head-scalp'), ...
        struct('fiducialLabels',{landmarks.labels},'coordinatesMm',landmarks.coordinatesMm, ...
        'coordinateFrame','capMakerPreCropWorldMm','showFigures',false,'saveFigures',false));
    inputs=struct('anatomy','anatomy','segmentation','segmentation','scalp','printable-scalp', ...
        'fiducials',selected.artifacts.fiducials);
    target=struct('edgeMarginMM',0,'bedMarginMM',0,'landmarkWarnDistanceMm',inf);
    cfg=struct('nElectrodes',4,'force',true,'showFigures',false,'saveFigures',false, ...
        'verbose',false,'symmetryToleranceMm',2,'engineOptions',struct('targetOptions',target));
    deferred=nhpulseDeferQcFigures(); %#ok<NASGU>
    before=findall(groot,'Type','figure');
    figureCleaner=onCleanup(@() closeNewFigures(before));
    for mode={'uniform','symmetric','landmark1020'}
        cfg.eegPlacementMode=mode{1}; cfg.artifactKey=[mode{1} '-eeg'];
        cfg.outputFile=fullfile(root,[mode{1} '_layout']);
        cfg.showFigures=strcmp(mode{1},'landmark1020') && ~isempty(p.Results.screenshotFile);
        result=nhpulseServiceBuildEegLayout(context,inputs,cfg);
        assert(numel(result.result.names)==4 && all(strcmp(result.result.siteRoles,'EEG')));
        assert(isfile(result.result.reportMat) && isfile(result.result.customLocationsFile));
        loaded=load(result.result.reportMat); assert(strcmp(loaded.out.siteRoles{1},'EEG'));
        if strcmp(mode{1},'landmark1020')
            assert(isequal(result.result.eegSiteLabels,{'C3';'C4';'P3';'P4'}));
            assert(~isfield(result.result.targetOptions,'eegReferenceSurface'));
            L=result.result.targetOptions.anatomicalLandmarksMm;
            superior=result.result.targetDiagnostics.anatomicalSuperiorAxisMm;
            assert(all((result.result.layoutCoordinatesMm-0.5*(L.Lpa+L.Rpa))*superior'>0), ...
                'Central/parietal template sites must be superior to the ear plane, not on the ventral head.');
            if ~isempty(p.Results.screenshotFile)
                exportgraphics(result.result.figure,char(p.Results.screenshotFile),'Resolution',150);
            end
        end
    end
    clear figureCleaner deferred;
    app=nhpulseApp(root,'visible','off','persistSession',false,'discoverLegacy','never');
    appCleaner=onCleanup(@() close(app.Figure));
    app.SetStageSettings('design',struct('capMode','eegOnly','includeImplants',false,'nEeg',4,'confirmStageLaunches',false));
    cfg=rmfield(cfg,{'artifactKey','outputFile','nElectrodes'}); cfg.nEeg=4; cfg.showFigures=false;
    app.SetStageSettings('combined',cfg);
    assert(app.Figure.UserData.stageConfigs.design.nEeg==4);
    app.SetStageSettings('design',struct('capMode','eegOnly','includeImplants',false,'nEeg',6,'confirmStageLaunches',false));
    assert(app.Figure.UserData.stageConfigs.combined.nEeg==6);
    app.SetStageSettings('combined',cfg);
    index=find(startsWith(app.WorkflowList.Items,'Final electrode layout'),1);
    app.WorkflowList.Value=app.WorkflowList.Items{index};
    app.WorkflowList.ValueChangedFcn(app.WorkflowList,[]);
    app.LaunchButton.ButtonPushedFcn(app.LaunchButton,[]);
    assert(strcmp(app.Figure.UserData.operation.status,'completed'));
    final=nhpulseResolveArtifact(context,'combined-layout'); S=load(final.path);
    assert(strcmp(S.out.targetOptions.placementMode,'landmark1020') && numel(S.out.names)==4);
    assert(any(strcmp({final.artifact.parents.artifactId},'model-fiducials')));
    report=struct('passed',true);
end
function closeNewFigures(before)
    now=findall(groot,'Type','figure'); delete(now(~ismember(now,before)));
end
