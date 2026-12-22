function report=nhpulseTestWireRoutingReports()
% Saved-layout routing, bed translation, data-only reports, and provenance.
    root=tempname; mkdir(root); cleaner=onCleanup(@() cleanup(root));
    [x,y]=meshgrid(-40:2:40,-35:2:35); V=[x(:),y(:),zeros(numel(x),1)];
    TRskin=triangulation(delaunay(V(:,1),V(:,2)),V);
    meta=struct('align',struct('R',eye(3)),'print',struct('T_world2print',eye(4)));
    scalpFile=fullfile(root,'skin.mat'); save(scalpFile,'TRskin','meta');
    ear=struct('coordinateFrame','capMakerPrintMm','leftCenterMm',[-37 0 0], ...
        'exclusionCenters',[-37 0 0;37 0 0],'exclusionRadiusMM',[2;2], ...
        'paintedExclusionCoordinatesMm',[0 31 0]);
    data=ear; earFile=fullfile(root,'ears.mat'); save(earFile,'data');
    implant=struct('coordinateFrame','capMakerPrintMm', ...
        'keepoutPoly',polyshape([-8 8 8 -8],[-3 -3 8 8]));
    data=implant; implantFile=fullfile(root,'implant.mat'); save(implantFile,'data');
    data=struct('names',{{'customEEG1';'customEEG2';'customTES1'}}, ...
        'siteRoles',{{'EEG';'EEG';'TES'}},'coordinateFrame','capMakerPrintMm', ...
        'layoutCoordinatesMm',[-24 20 0;24 20 0;0 24 0], ...
        'skinSource',struct('cacheFile',scalpFile),'earExclusions',ear, ...
        'implantExclusions',implant);
    layout=data; layoutFile=fullfile(root,'layout.mat'); save(layoutFile,'data');
    settings=struct('bedMarginMm',0,'holderRadiusMm',3,'holderHeightMm',2, ...
        'bundleDiameterMm',2,'exitPointMm',[0 -24 0]);
    args={'routingOptions',settings,'showFigures',false,'saveFigures',false,'verbose',false};
    out=acsPlanEegWireRouting(layoutFile,args{:},'outputFile',fullfile(root,'plan.mat'));
    assert(out.passed&&numel(out.routes)==2&&strcmp(out.frameSource,'scalpMetadataRasAxes'));
    assert(isscalar(out.obstacles.polygonsXY)&&isscalar(out.excludedVertexInd));
    S=load(out.outputFile); assert(isequal(fieldnames(S),{'data'})&&~isfield(S.data,'figure'));
    J=jsondecode(fileread(out.jsonFile)); assert(J.passed&&~isfield(J,'surfaceMesh'));
    assert(numel(out.source.meshSha256)==64);
    % Manufacturing translation must not move the plan relative to model-frame keepouts.
    lifted=layout; lifted.modelLayoutCoordinatesMm=layout.layoutCoordinatesMm;
    lifted.layoutCoordinatesMm=layout.layoutCoordinatesMm+[0 0 8];
    lifted.tpeAssemblyBedLift=struct('zShiftMm',8);
    a=acsPlanEegWireRouting(lifted,args{:},'outputFile',fullfile(root,'lifted.mat'));
    assert(isequaln(out.routes,a.routes)&&a.sourceBedLiftRemovedMm==8);
    lifted=rmfield(lifted,'modelLayoutCoordinatesMm');
    b=acsPlanEegWireRouting(lifted,args{:},'outputFile',fullfile(root,'fallback.mat'));
    assert(isequaln(out.routes,b.routes));
    embedded=rmfield(lifted,'skinSource');
    embedded.meshes.skin=triangulation(TRskin.ConnectivityList,TRskin.Points+[0 0 8]);
    c=acsPlanEegWireRouting(embedded,args{:},'outputFile',fullfile(root,'embedded.mat'));
    assert(isequaln(out.routes,c.routes));
    invalid=layout; invalid.implantExclusions=rmfield(implant,'coordinateFrame');
    rejected=false;
    try
        acsPlanEegWireRouting(invalid,args{:},'outputFile',fullfile(root,'invalid.mat'));
    catch ME
        rejected=strcmp(ME.identifier,'acsPlanEegWireRouting:Frame');
    end
    assert(rejected);
    % The service discovers keepouts through layout ancestry and registers all parents.
    context=nhpulseCreateProjectContext(root,'wire-routing-test');
    nhpulseRecordArtifact(root,context.runId,'scalp','nhpulse.scalpModel',scalpFile);
    nhpulseRecordArtifact(root,context.runId,'ears','nhpulse.exclusion',earFile,'parentKeys',{'scalp'});
    nhpulseRecordArtifact(root,context.runId,'implant','nhpulse.exclusion',implantFile,'parentKeys',{'scalp'});
    nhpulseRecordArtifact(root,context.runId,'layout','nhpulse.combinedLayout',layoutFile, ...
        'parentKeys',{'scalp','ears','implant'});
    config=struct('routingOptions',settings,'showFigures',false,'saveFigures',false,'verbose',false);
    result=nhpulseServicePlanEegWireRouting(context,struct('layout','layout','scalp','scalp'),config);
    handle=nhpulseResolveArtifact(context,result.artifacts.plan.artifactKey);
    assert(strcmp(handle.type,'nhpulse.wireRoutingPlan')&&strcmp(handle.status,'current'));
    assert(numel(handle.artifact.parents)==4);
    assert(result.result.passed);
    data=ear; data.exclusionRadiusMM=[3;3]; save(earFile,'data');
    stale=nhpulseResolveArtifact(context,handle.artifactKey,'requireCurrent',false);
    assert(strcmp(stale.status,'stale'));
    report=struct('passed',true);
end
function cleanup(folder)
    folder=char(java.io.File(folder).getCanonicalPath());
    temp=char(java.io.File(tempdir).getCanonicalPath());
    if isfolder(folder)&&startsWith(lower(folder),[lower(temp) filesep]), rmdir(folder,'s'); end
end
