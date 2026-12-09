function report = nhpulseTestOptionalWorkflows()
% NHPULSETESTOPTIONALWORKFLOWS Exercise EEG-only and trace-free placement.
    root = tempname; mkdir(root);
    cleanup = onCleanup(@() rmdir(root,'s'));
    nhpulseRunSyntheticSmokeTest(root,'showFigures',false, ...
        'saveFigures',false,'verbose',false);
    context = nhpulseCreateProjectContext(root,'nhpulse-synthetic-smoke');
    inputs = struct('anatomy','anatomy','segmentation','segmentation', ...
        'scalp','full-head-scalp');
    config = struct('nElectrodes',4,'showFigures',false, ...
        'saveFigures',false,'verbose',false,'force',true);
    eeg = nhpulseServiceBuildEegLayout(context,inputs,config);
    assert(strcmp(eeg.artifacts.layout.type,'nhpulse.combinedLayout'));
    assert(all(strcmp(eeg.result.siteRoles,'EEG')) && isempty(eeg.result.tesNames));
    assert(numel(eeg.result.names)==4 && strcmp(eeg.artifacts.layout.status,'current'));
    baseline=findall(groot,'Type','figure');
    qcGuard=nhpulseDeferQcFigures();
    placement = nhpulseServicePlaceHeadpost(context, ...
        struct('scalp','full-head-scalp','segmentation','segmentation'), ...
        struct('interactive',false,'showFigures',true,'saveFigures',false, ...
        'verbose',false,'placementOptions',struct('meshScale',0.2)));
    assert(isempty(placement.result.placement.trace.coordinatesMm));
    assert(all(isfinite(placement.result.placement.placement.pose.centerXYMm)));
    assert(strcmp(placement.artifacts.placement.status,'current'));
    created=findall(groot,'Type','figure'); created=created(~ismember(created,baseline));
    assert(~isempty(created) && all(arrayfun(@(x) strcmp(x.Visible,'off'),created)));
    delete(created); clear qcGuard;
    app = nhpulseApp(root,'visible','off','discoverLegacy','never');
    windowCleanup = onCleanup(@() close(app.Figure));
    app.SetStageSettings('design',struct('capMode','eegOnly','includeImplants',false));
    items = app.WorkflowList.Items;
    for name = {'Implants','Stimulation target','Candidate layout','Lead field and optimization'}
        assert(any(startsWith(items,[name{1} '  [Not applicable]'])));
    end
    idx = find(startsWith(items,'Final electrode layout'),1);
    app.WorkflowList.Value = items{idx};
    app.WorkflowList.ValueChangedFcn(app.WorkflowList,[]);
    assert(strcmp(app.LaunchButton.Enable,'on'));
    report = struct('passed',true);
    fprintf('Optional implant and EEG-only workflow checks passed.\n');
end
