function report=nhpulseTestCandidateGrowth()
% Exercise two small growth rounds, interruption recovery, and stable replay.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    smoke=nhpulseRunSyntheticSmokeTest(root,'showFigures',false,'saveFigures',false,'verbose',false);
    context=nhpulseCreateProjectContext(root,'nhpulse-synthetic-smoke');
    quiet=struct('showFigures',false,'saveFigures',false,'verbose',false);
    config=quiet; config.nElectrodes=8;
    nhpulseServiceBuildCandidateLayout(context, ...
        struct('anatomy','anatomy','segmentation','segmentation','scalp','full-head-scalp'),config);
    nhpulseServiceSelectTarget(context,struct('anatomy','anatomy','segmentation','segmentation'), ...
        struct('targetVoxel',smoke.synthetic.demoTargets.targetVoxel,'showFigures',false,'saveFigures',false));
    inputs=struct('layout','candidate-layout','segmentation','segmentation','target','stimulation-target');
    config=quiet; config.rounds=2; config.nNew=1;
    config.modeling=struct('mode','dummy','activeElectrodeCount',4,'verbose',false);
    config.engineOptions=struct('poolSize',32,'minDistanceFromExistingMm',6, ...
        'minDistanceAmongNewMm',6,'strapExclusionMode','none');
    previous=getappdata(groot,'nhpulseOperationSink');
    sinkCleanup=onCleanup(@() setappdata(groot,'nhpulseOperationSink',previous));
    setappdata(groot,'nhpulseOperationSink',struct('report',@interrupt));
    caught=false;
    try
        nhpulseServiceRunCandidateGrowth(context,inputs,config);
    catch err
        if ~strcmp(err.identifier,'nhpulseTest:Cancelled'), rethrow(err); end
        caught=true;
    end
    assert(caught,'The test must interrupt after the first expanded layout checkpoint.');
    clear sinkCleanup;
    file=fullfile(root,'artifacts',context.runId,'growth','checkpoint.mat');
    saved=load(file,'state');
    assert(numel(saved.state.rounds)==2 && ~isempty(saved.state.rounds{1}.montage));
    firstLf=nhpulseResolveArtifact(context,saved.state.rounds{1}.leadField);
    before=dir(firstLf.path);
    % Older adapters could register the request despite missing solver products.
    out=struct('t1File',smoke.synthetic.t1File,'simulationTag','missing_run');
    invalid=fullfile(root,'incomplete_request.mat'); save(invalid,'out');
    key=[saved.state.token '-r1-lf'];
    nhpulseRecordArtifact(root,context.runId,key,'nhpulse.leadField',invalid, ...
        'parentKeys',{saved.state.rounds{2}.layout,'segmentation'});
    state=saved.state; state.rounds{2}.leadField=key; save(file,'state');
    resumed=nhpulseServiceRunCandidateGrowth(context,inputs,config);
    assert(strcmp(saved.state.token,resumed.result.token));
    after=dir(firstLf.path); assert(before.datenum==after.datenum);
    value=acsLoadDataReport(resumed.artifacts.layout.path);
    assert(numel(value.out.names)==10);
    initial=nhpulseResolveArtifact(context,'candidate-layout');
    source=acsLoadDataReport(initial.path);
    assert(isequal(value.out.names(1:8),source.out.names));
    assert(max(abs(value.out.layoutCoordinatesMm(1:8,:)-source.out.layoutCoordinatesMm),[],'all')<1e-6);
    replay=nhpulseServiceRunCandidateGrowth(context,inputs,config);
    assert(strcmp(resumed.result.token,replay.result.token));
    checked=nhpulseCheckManifest(nhpulseLoadManifest(context.manifestFile),'verbose',false,'verifyContent',true);
    assert(all(strcmp({checked.checks.status},'current')));
    report=struct('passed',true,'candidateCount',10);
    fprintf('Candidate growth passed: 8 -> 9 -> 10, incomplete-request repair, cancellation/resume and replay.\n');
end

function interrupt(message,~)
    if startsWith(message,'Growth round 1: generating')
        error('nhpulseTest:Cancelled','Simulated interruption before the next solve.');
    end
end
