function report=nhpulseTestEegPlacementServices()
% Mock layout I/O to check frame conversion and registered EEG dependencies.
    root=tempname; mkdir(root); cleaner=onCleanup(@() rmdir(root,'s'));
    oldPath=path; pathCleaner=onCleanup(@() path(oldPath));
    context=nhpulseCreateProjectContext(root,'eeg-service-test');
    anatomy=fullfile(root,'head.nii'); write(anatomy,'fixture');
    seg=fullfile(root,'labels.nii'); write(seg,'fixture');
    record('anatomy','nhpulse.anatomy',anatomy,{});
    record('segmentation','nhpulse.segmentation',seg,{'anatomy'});
    TRskin=triangulation([1 2 3;1 4 2;2 4 3;3 4 1],[0 0 10;-10 0 0;10 0 0;0 10 0]);
    TRfiducialHead=TRskin;
    meta=struct('align',struct('R',eye(3)),'print',struct('T_world2print',eye(4),'T_print2world',eye(4)));
    source=fullfile(root,'source.mat'); save(source,'TRskin','TRfiducialHead','meta');
    record('full-head-scalp','nhpulse.scalpModel',source,{'segmentation'});
    angle=0.45; R=[cos(angle) -sin(angle) 0;sin(angle) cos(angle) 0;0 0 1];
    T=eye(4); T(1:3,4)=[8;-7;2];
    meta.align.R=R; meta.print.T_world2print=T; meta.print.T_print2world=inv(T);
    target=fullfile(root,'target.mat'); save(target,'TRskin','TRfiducialHead','meta');
    record('printable-scalp','nhpulse.scalpModel',target,{'full-head-scalp'});
    out=struct('labels',{{'Nas';'Ini';'Lpa';'Rpa'}}, ...
        'coordinatesMm',[0 20 0;0 -20 0;-20 0 0;20 0 0], ...
        'source',struct('file',source,'coordinateFrame','capMakerPreCropWorldMm'));
    fidFile=fullfile(root,'fiducials.mat'); save(fidFile,'out');
    record('model-fiducials','nhpulse.fiducials',fidFile,{'full-head-scalp'});
    stub=fullfile(root,'stub'); mkdir(stub);
    body=sprintf([ ...
        'p=inputParser; p.KeepUnmatched=true;\n' ...
        'addParameter(p,''outputFile'',''''); addParameter(p,''targetOptions'',struct());\n' ...
        'addParameter(p,''eegTargetOptions'',struct()); addParameter(p,''nElectrodes'',4);\n' ...
        'parse(p,varargin{:}); q=p.Results; if ~isempty(fieldnames(q.eegTargetOptions)), q.targetOptions=q.eegTargetOptions; end\n' ...
        'out=struct(''reportMat'',[q.outputFile ''_report.mat''],''names'',{{''customEEG1'';''customEEG2'';''customEEG3'';''customEEG4''}}, ...\n' ...
        '''siteRoles'',{{''EEG'';''EEG'';''EEG'';''EEG''}},''layoutCoordinatesMm'',zeros(4,3),''targetOptions'',q.targetOptions);\n' ...
        'folder=fileparts(out.reportMat); if ~isfolder(folder), mkdir(folder); end; save(out.reportMat,''out'');\nend\n']);
    write(fullfile(stub,'acsMakeRoastCapMakerLayout.m'),sprintf('function out=acsMakeRoastCapMakerLayout(~,varargin)\n%s',body));
    write(fullfile(stub,'acsAssembleTesEegCapMakerLayout.m'),sprintf('function out=acsAssembleTesEegCapMakerLayout(~,~,varargin)\n%s',body));
    addpath(stub,'-begin'); clear acsMakeRoastCapMakerLayout acsAssembleTesEegCapMakerLayout;
    inputs=struct('anatomy','anatomy','segmentation','segmentation','scalp','printable-scalp','fiducials','model-fiducials');
    cfg=struct('nElectrodes',4,'eegPlacementMode','symmetric','showFigures',false,'saveFigures',false, ...
        'force',true,'artifactKey','paired-layout','outputFile',fullfile(root,'paired'));
    paired=nhpulseServiceBuildEegLayout(context,inputs,cfg);
    assert(strcmp(paired.result.targetOptions.placementMode,'surfaceSymmetric'));
    expected=out.coordinatesMm*R'+T(1:3,4)';
    labels=out.labels;
    for j=1:4, assert(norm(paired.result.targetOptions.anatomicalLandmarksMm.(labels{j})-expected(j,:))<1e-10); end
    assert(any(strcmp({paired.artifacts.layout.artifact.parents.artifactId},'model-fiducials')));
    cfg.eegPlacementMode='uniform'; cfg.artifactKey='uniform-layout'; cfg.outputFile=fullfile(root,'uniform');
    uniform=nhpulseServiceBuildEegLayout(context,rmfield(inputs,'fiducials'),cfg);
    assert(strcmp(uniform.result.targetOptions.placementMode,'surfaceVoronoi'));
    assert(~any(strcmp({uniform.artifacts.layout.artifact.parents.artifactId},'model-fiducials')));
    saved=load(fidFile); out=saved.out;
    out.coordinatesMm=expected; out.source.file=target; out.source.coordinateFrame='capMakerPrintMm';
    printFidFile=fullfile(root,'print-fiducials.mat'); save(printFidFile,'out');
    record('printed-fiducials','nhpulse.fiducials',printFidFile,{'printable-scalp'});
    printInputs=inputs; printInputs.fiducials='printed-fiducials';
    printConfig=cfg; printConfig.eegPlacementMode='symmetric';
    printConfig.artifactKey='printed-frame-layout'; printConfig.outputFile=fullfile(root,'printed-frame');
    printed=nhpulseServiceBuildEegLayout(context,printInputs,printConfig);
    for j=1:4, assert(norm(printed.result.targetOptions.anatomicalLandmarksMm.(labels{j})-expected(j,:))<1e-10); end
    cfg.eegPlacementMode='landmark1020'; cfg.artifactKey='landmark-layout'; cfg.outputFile=fullfile(root,'landmark');
    landmark=nhpulseServiceBuildEegLayout(context,inputs,cfg);
    assert(strcmp(landmark.result.targetOptions.placementMode,'landmark1020'));
    candidate=fullfile(root,'candidate.mat'); copyfile(uniform.result.reportMat,candidate);
    record('candidate','nhpulse.candidateLayout',candidate,{'printable-scalp'});
    montage=fullfile(root,'montage.mat'); out=struct('selectedNames',{{'custom1'}},'selectedCurrentsMa',1); save(montage,'out');
    record('montage','nhpulse.optimizedMontage',montage,{'candidate'});
    cfg.artifactKey='combined-layout'; cfg.outputFile=fullfile(root,'combined');
    combined=nhpulseServiceBuildCombinedLayout(context,struct('layout','candidate','montage','montage', ...
        'scalp','printable-scalp','fiducials','model-fiducials'),cfg);
    assert(strcmp(combined.result.targetOptions.placementMode,'landmark1020'));
    assert(any(strcmp({combined.artifacts.layout.artifact.parents.artifactId},'model-fiducials')));
    value=load(fidFile); out=value.out; out.coordinatesMm(1,1)=1; save(fidFile,'out');
    stale=nhpulseResolveArtifact(context,'paired-layout','requireCurrent',false);
    current=nhpulseResolveArtifact(context,'uniform-layout');
    assert(strcmp(stale.status,'stale')&&strcmp(current.status,'current'));
    clear acsMakeRoastCapMakerLayout acsAssembleTesEegCapMakerLayout;
    clear pathCleaner;
    report=struct('passed',true);
    function record(key,type,file,parents)
        nhpulseRecordArtifact(root,context.runId,key,type,file,'parentKeys',parents);
    end
end
function write(file,value)
    fid=fopen(file,'w'); guard=onCleanup(@() fclose(fid)); fprintf(fid,'%s',value);
end
