function report=nhpulseTestManufacturingBedClearance(varargin)
% Regression: holders below high Velcro loops must lift the entire assembly.
    p=inputParser; addParameter(p,'exportStls',false,@islogical); parse(p,varargin{:});
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    % A tilted surface with sites above z=0 but hexagonal corners below it.
    [X,Y]=meshgrid(-10:5:10); Z=1+0.5*X;
    mesh=surf2patch(X,Y,Z,'triangles');
    TRskin=triangulation(mesh.faces,mesh.vertices);
    N=vertexNormal(TRskin);
    if mean(N(:,3))<0, TRskin=triangulation(mesh.faces(:,[1 3 2]),mesh.vertices); end
    scalpFile=fullfile(root,'skin.mat'); save(scalpFile,'TRskin');
    layout=struct('names',{{'customTES1';'customEEG1'}}, ...
        'siteRoles',{{'tES';'EEG'}},'layoutCoordinatesMm',[0 -5 1;0 5 1]);
    plan=struct('anchorsMm',[10 0 6],'normals',[0 0 1],'outDirs',[1 0 0]);
    anchorFile=fullfile(root,'anchors.mat'); save(anchorFile,'plan');
    args={'skinCacheFile',scalpFile,'holderOutsideDiaMm',24, ...
        'holderNormalMode','vertex','railSurfaceMaxFaces',120,'railEdgeMarginMm',0,'railZThresholdMm',0, ...
        'earExclusionMode','none','earElectrodePolicy','ignore', ...
        'strapMode','none','strapElectrodePolicy','ignore','velcroAnchorMode','file', ...
        'velcroAnchorFile',anchorFile,'holderBedClearancePolicy','error', ...
        'holderMinBedClearanceMm',1,'showFigures',false,'saveFigures',false, ...
        'verbose',false,'force',true,'saveMeshMat',false};
    baseline=acsBuildCapMakerManufacturingStl(layout,args{:},'preflightOnly',true, ...
        'outputDir',fullfile(root,'baseline'),'zBedMm',-100);
    assert(baseline.tpeAssemblyBedLift.zShiftMm==0);
    assert(min(baseline.meshes.holders.Points(:,3))<0,'The fixture must reproduce a bed-crossing holder.');
    assert(min(baseline.velcroAnchors.extraPoints(:,3))>0,'Anchors must not be the limiting component.');
    lifted=acsBuildCapMakerManufacturingStl(layout,args{:},'preflightOnly',true, ...
        'outputDir',fullfile(root,'lifted'),'zBedMm',0);
    dz=lifted.tpeAssemblyBedLift.zShiftMm;
    assert(dz>0 && min(lifted.meshes.holders.Points(:,3))>=1-1e-9);
    assert(min(lifted.meshes.rails.Points(:,3))>=lifted.options.tpeAssemblyBedClearanceMm-1e-9);
    for name={'holders','rails'}
        delta=lifted.meshes.(name{1}).Points-baseline.meshes.(name{1}).Points;
        assert(max(abs(delta-[0 0 dz]),[],'all')<1e-9,'Relative TPE geometry changed.');
    end
    assert(max(abs(lifted.velcroAnchors.anchors-baseline.velcroAnchors.anchors-[0 0 dz]),[],'all')<1e-9);
    assert(isequal(lifted.modelLayoutCoordinatesMm,layout.layoutCoordinatesMm));
    assert(max(abs(lifted.printLayoutCoordinatesMm-layout.layoutCoordinatesMm-[0 0 dz]),[],'all')<1e-9);
    assert(max(abs(reshape([lifted.holderInfo.holeAxis],3,[])- ...
        reshape([baseline.holderInfo.holeAxis],3,[])),[],'all')<1e-9);
    planArgs={'editMode','never','force',true,'showFigures',false,'saveFigures',false,'verbose',false};
    first=acsPlanVelcroAnchors(baseline,planArgs{:},'outputFile',fullfile(root,'plan_before.mat'));
    second=acsPlanVelcroAnchors(lifted,planArgs{:},'outputFile',fullfile(root,'plan_after.mat'));
    assert(max(abs(first.anchorsMm-second.anchorsMm),[],'all')<1e-7, ...
        'Anchor planning must use model-frame rails, not add the print lift twice.');
    if p.Results.exportStls
        printed=acsBuildCapMakerManufacturingStl(layout,args{:},'preflightOnly',false, ...
            'outputDir',fullfile(root,'printed'),'zBedMm',0,'voxelSizeMm',1, ...
            'keepLargestTpe',false,'minFinalTpeComponentVoxels',0);
        assert(isfile(printed.tpeStlFile) && isfile(printed.plaStlFile));
        assert(printed.meshInfo.tpeClosure.isClosedManifold);
        assert(min(printed.meshes.holders.Points(:,3))>=1-1e-9);
    end
    report=struct('passed',true,'zShiftMm',dz);
    fprintf('Manufacturing bed clearance passed: uniform assembly lift %.6g mm.\n',dz);
end
