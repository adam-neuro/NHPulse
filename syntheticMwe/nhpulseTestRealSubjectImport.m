function report=nhpulseTestRealSubjectImport(varargin)
% Exercise real-subject app import and physical scan engines using toy files.
% Does not access the maintainer's MRI/phone data or run GetDP.
    p=inputParser; addParameter(p,'includeElectricalGeometry',false,@islogical);
    addParameter(p,'showQc',false,@islogical); parse(p,varargin{:});
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    source=nhpulseCreateSyntheticRoastReadyData(fullfile(root,'source'), ...
        'phoneScanMaxFaces',1200,'phoneScanInflationMm',0, ...
        'phoneScanScale',1,'showFigure',false,'saveFigure',false,'verbose',false);
    labels=nhpulseReadNiftiVolume(source.maskFile);
    [~,rawHeader]=nhpulseReadSimpleNifti(source.maskFile);
    headFile=fullfile(root,'source','head.nii');
    nhpulseWriteSimpleNifti(headFile,uint8(labels>0 & labels~=6),rawHeader.mat,'uint8');
    project=fullfile(root,'project'); mkdir(project);
    createdNames={}; createdVisibility={};
    oldCreate=get(groot,'DefaultFigureCreateFcn');
    createCleanup=onCleanup(@() set(groot,'DefaultFigureCreateFcn',oldCreate));
    if p.Results.showQc, set(groot,'DefaultFigureCreateFcn',@capture); end
    app=nhpulseApp(project,'visible','off','discoverLegacy','never','persistSession',false);
    guiCleanup=onCleanup(@() closeIfValid(app.Figure));
    request=struct('projectRoot',project,'subjectId','testSubject','runLabel','Real import fixture', ...
        'inputs',struct('t1File',source.t1File,'maskFile',source.maskFile, ...
        'surfaceMaskFile',headFile,'phoneScanFile',source.phoneScanPlyFile));
    imported=app.ImportSubject(request); context=imported.context;
    assert(~strcmp(imported.inputs.t1File,source.t1File));
    assert(isequaln(nhpulseReadNiftiVolume(imported.inputs.t1File),nhpulseReadNiftiVolume(source.t1File)));
    assert(strcmp(nhpulseResolveArtifact(context,'head-surface-mask').status,'current'));
    quiet=struct('showFigures',p.Results.showQc,'saveFigures',false,'force',true);
    cfg=quiet; cfg.maxFaces=1200; app.SetStageSettings('scalp',cfg); launch(app,'Scalp model');
    scalp=nhpulseResolveArtifact(context,'full-head-scalp');
    S=load(scalp.path,'cacheInfo'); assert(strcmp(S.cacheInfo.maskInfo.surfaceSource,'surfaceMaskFile'));
    cfg=quiet; cfg.interactive=false; app.SetStageSettings('phoneCrop',cfg); launch(app,'Phone scan crop');
    model=source.modelFiducials;
    out=model; out.source.file=scalp.path;
    modelFile=fullfile(project,'modelFiducials.mat'); save(modelFile,'out');
    nhpulseRecordArtifact(project,context.runId,'model-fiducials','nhpulse.fiducials',modelFile, ...
        'parentKeys',{'full-head-scalp'});
    out=source.phoneFiducials;
    phoneFile=fullfile(project,'phoneFiducials.mat'); save(phoneFile,'out');
    nhpulseRecordArtifact(project,context.runId,'phone-fiducials','nhpulse.fiducials',phoneFile, ...
        'parentKeys',{'phone-head'});
    app.RefreshButton.ButtonPushedFcn([],[]);
    cfg=quiet; cfg.icpIterations=0; app.SetStageSettings('phoneRegistration',cfg);
    launch(app,'Phone scan registration');
    registration=nhpulseResolveArtifact(context,'phone-registration');
    saved=load(registration.path,'out'); assert(strcmp(saved.out.targetCoordinateFrame,'capMakerPreCropWorldMm'));
    assert(all(isfinite(saved.out.rotation(:)))&&all(isfinite(saved.out.translationMm(:))));
    if p.Results.showQc
        points=saved.out.meshes.TRregisteredPhone.Points;
        out=struct('objectName','headpost','type','phoneScanObjectSelection', ...
            'coordinateFrame','capMakerPreCropWorldMm','selectedRows',[1;2;3], ...
            'selectedCoordinatesMm',points(1:3,:));
        save(fullfile(fileparts(registration.path),'phoneObject.mat'),'out');
        cfg=quiet; cfg.editMode='never'; cfg.force=false;
        app.SetStageSettings('phoneObject',cfg); launch(app,'Phone implant exclusion (optional)');
    end
    cfg=quiet; cfg.engineOptions=struct('smoothingIterations',2,'surfaceSmoothingIterations',1,'dentRepairMode','off');
    cfg.excludePhoneObject=false;
    app.SetStageSettings('phoneWarp',cfg); launch(app,'Phone scalp warp');
    warp=nhpulseResolveArtifact(context,'warped-scalp');
    assert(any(strcmp({warp.artifact.parents.artifactId},'phone-registration')));
    cfg=quiet; cfg.cropPlaneMode='autoSelect'; cfg.skinMaxFaces=400;
    cfg.showFigures=false;
    app.SetStageSettings('crop',cfg); launch(app,'Printable crop');
    printable=nhpulseResolveArtifact(context,'printable-scalp');
    assert(any(strcmp({printable.artifact.parents.artifactId},'warped-scalp')));
    % Missing electrical labels must never fall back to original segmentation.
    cfg=quiet; app.SetStageSettings('layout',cfg);
    rejected=false;
    try, launch(app,'Candidate layout');
    catch err, rejected=strcmp(err.identifier,'nhpulseApp:RequiredArtifactMissing') && contains(err.message,'model-segmentation'); end
    assert(rejected);
    if p.Results.includeElectricalGeometry
        app.SetStageSettings('design',struct('includeImplants',false,'usePhoneScan',true));
        cfg=quiet; cfg.bundleOptions=struct('maxFacesPerTissue',800,'skinShellMaxFaces',4000);
        app.SetStageSettings('electricalGeometry',cfg); launch(app,'Warped electrical geometry');
        electrical=nhpulseResolveArtifact(context,'model-segmentation');
        assert(~strcmp(electrical.path,imported.inputs.maskFile));
        assert(any(strcmp({electrical.artifact.parents.artifactId},'electrical-surface-bundle')));
    end
    % Geometry checks fail before creating any destination products.
    bad=fullfile(root,'bad.nii'); shifted=rawHeader.mat; shifted(1,4)=shifted(1,4)+1;
    nhpulseWriteSimpleNifti(bad,uint8(labels),shifted,'uint8');
    badInputs=request.inputs; badInputs.maskFile=bad; destination=fullfile(root,'rejected');
    caught=false;
    try, nhpulseImportSubjectProject(destination,badInputs);
    catch err, caught=strcmp(err.identifier,'nhpulseImportSubjectProject:GridMismatch'); end
    assert(caught && ~isfolder(destination));
    % No-phone imports remain valid and independent of the scan branch.
    noPhone=rmfield(request.inputs,{'phoneScanFile','surfaceMaskFile'});
    second=nhpulseImportSubjectProject(fullfile(root,'mriOnly'),noPhone,'subjectId','mriOnly');
    assert(~second.context.metadata.usePhoneScan);
    nhpulseResolveArtifact(second.context,'segmentation');
    if p.Results.showQc
        assert(numel(createdNames)>=5,'Phone QC factories were not all exercised.');
        assert(all(strcmp(createdVisibility,'off')),'A phone workflow QC figure flashed before app collection.');
        assert(app.Results.Count()>=5,'Phone QC figures did not reach the Results tabs.');
        figures=findall(groot,'Type','figure');
        for i=1:numel(figures)
            if isequal(figures(i).CreateFcn,@capture), figures(i).CreateFcn=[]; end
        end
    end
    clear createCleanup;
    clear guiCleanup;
    report=struct('passed',true,'electricalGeometry',p.Results.includeElectricalGeometry);
    fprintf('Real-subject import and phone workflow self-test: PASS\n');
    function capture(fig,~)
        if contains(lower(fig.Name),'qc')
            createdNames{end+1}=fig.Name;
            createdVisibility{end+1}=fig.Visible;
        end
    end
end
function launch(app,name)
    items=app.WorkflowList.Items; index=find(startsWith(items,[name '  [']),1); assert(~isempty(index));
    app.WorkflowList.Value=items{index}; app.WorkflowList.ValueChangedFcn([],[]);
    assert(strcmp(app.LaunchButton.Enable,'on'),['Disabled stage: ' name]);
    app.LaunchButton.ButtonPushedFcn([],[]);
end
function closeIfValid(fig)
    if isgraphics(fig,'figure'), close(fig); end
end
