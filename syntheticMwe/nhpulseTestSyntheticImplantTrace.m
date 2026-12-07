function report = nhpulseTestSyntheticImplantTrace()
% NHPULSETESTSYNTHETICIMPLANTTRACE Check preparation, replay, and crop changes.
    root=tempname; mkdir(root);
    cleanup=onCleanup(@() rmdir(root,'s'));
    context=nhpulseCreateProjectContext(root,'synthetic-implant', ...
        'metadata',struct('configurationPreset','syntheticFast','subjectId','test'));
    [x,y]=meshgrid(-30:5:30,-40:5:40);
    V=[x(:),y(:),30-0.005*x(:).^2-0.005*y(:).^2];
    TRskin=triangulation(delaunay(x(:),y(:)),V);
    file=fullfile(root,'scalp.mat'); save(file,'TRskin');
    nhpulseRecordArtifact(root,context.runId,'printable-scalp','nhpulse.scalpModel',file, ...
        'runMetadata',context.metadata);
    first=nhpulseServicePrepareSyntheticImplantTrace(context,struct('scalp','printable-scalp'), ...
        struct('verbose',false));
    assert(first.result.regenerated && strcmp(first.artifacts.trace.status,'current'));
    bytes=fileread(first.artifacts.trace.path);
    replay=nhpulseServicePrepareSyntheticImplantTrace(context,struct('scalp','printable-scalp'), ...
        struct('verbose',false));
    assert(~replay.result.regenerated && strcmp(bytes,fileread(replay.artifacts.trace.path)));
    V(:,3)=V(:,3)+2;
    TRskin=triangulation(TRskin.ConnectivityList,V); save(file,'TRskin');
    nhpulseRecordArtifact(root,context.runId,'printable-scalp','nhpulse.scalpModel',file);
    refreshed=nhpulseServicePrepareSyntheticImplantTrace(context,struct('scalp','printable-scalp'), ...
        struct('verbose',false));
    assert(refreshed.result.regenerated && strcmp(refreshed.artifacts.trace.status,'current'));
    assert(~strcmp(bytes,fileread(refreshed.artifacts.trace.path)));
    realContext=context; realContext.metadata=struct('subjectId','real');
    try
        nhpulseServicePrepareSyntheticImplantTrace(realContext,struct('scalp','printable-scalp'));
        error('nhpulseTestSyntheticImplantTrace:ExpectedFailure','Synthetic trace made for real data.');
    catch ME
        assert(strcmp(ME.identifier,'nhpulseServicePrepareSyntheticImplantTrace:NotSynthetic'));
    end
    report=struct('passed',true);
    fprintf('Synthetic implant-trace checks passed.\n');
end
