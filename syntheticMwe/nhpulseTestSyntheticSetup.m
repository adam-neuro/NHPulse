function report = nhpulseTestSyntheticSetup()
% NHPULSETESTSYNTHETICSETUP Exercise the app's project/run creation path.
    folder=tempname; mkdir(folder);
    cleanup=onCleanup(@() rmdir(folder,'s'));
    cancelTimer=timer('StartDelay',0.5,'ExecutionMode','fixedSpacing', ...
        'Period',0.5,'TimerFcn',@cancelSetup);
    timerCleanup=onCleanup(@() delete(cancelTimer));
    start(cancelTimer);
    canceled=nhpulseNewSyntheticRunDialog('newProject',folder,'testSynthetic');
    assert(~canceled.accepted && isempty(findall(groot,'Tag','nhpulseSyntheticSetup')));
    clear timerCleanup;
    app=nhpulseApp(folder,'visible','off','discoverLegacy','never');
    windowCleanup=onCleanup(@() closeIfValid(app.Figure));
    assert(isgraphics(app.NewProjectButton) && isgraphics(app.NewRunButton));
    assert(strcmp(app.NewRunButton.Enable,'off'));
    empty=app.CreateSyntheticRun(struct('accepted',false));
    assert(isempty(empty) && isempty(app.Figure.UserData.project.runs));
    request=struct('accepted',true,'mode','newProject', ...
        'projectRoot',fullfile(folder,'project'),'subjectId','testSynthetic', ...
        'runLabel','First synthetic design','preset','syntheticFast', ...
        'buildScalp',true,'showFigures',true);
    first=app.CreateSyntheticRun(request);
    assert(app.Results.Count()==2,'Synthetic anatomy and scalp QC must both be collected.');
    assert(strcmp(app.ProjectField.Value,first.context.projectRoot));
    assert(contains(app.RunDropDown.Value,first.context.runId));
    assert(startsWith(app.WorkflowList.Value,'Printable crop'));
    assert(strcmp(app.NewRunButton.Enable,'on'));
    firstManifest=fileread(first.context.manifestFile);
    firstAnatomy=nhpulseResolveArtifact(first.context,'anatomy');
    check=nhpulseCheckManifest(first.context.manifestFile,'verbose',false);
    assert(check.passed);
    assert(isfile(fullfile(first.runFolder,'workflowConfig.mat')));
    request.mode='newRun'; request.runLabel='Second synthetic design';
    request.buildScalp=false;
    second=app.CreateSyntheticRun(request);
    secondAnatomy=nhpulseResolveArtifact(second.context,'anatomy');
    assert(strcmp(firstAnatomy.path,secondAnatomy.path));
    assert(~strcmp(first.runFolder,second.runFolder));
    assert(strcmp(fileread(first.context.manifestFile),firstManifest));
    assert(contains(app.RunDropDown.Value,second.context.runId));
    assert(startsWith(app.WorkflowList.Value,'Scalp model'));
    project=nhpulseOpenProject(first.context.projectRoot,'discoverLegacy',false,'verbose',false);
    assert(numel(project.runs)==2 && isempty(project.issues));
    try
        nhpulseCreateSyntheticRun(first.context.projectRoot,'mode','newProject');
        error('nhpulseTestSyntheticSetup:ExpectedFailure','Nonempty project accepted.');
    catch ME
        assert(strcmp(ME.identifier,'nhpulseCreateSyntheticRun:ProjectNotEmpty'));
    end
    try
        nhpulseCreateSyntheticRun(first.context.projectRoot,'mode','newRun', ...
            'sourceContext',first.context,'runId',first.context.runId);
        error('nhpulseTestSyntheticSetup:ExpectedFailure','Existing run accepted.');
    catch ME
        assert(strcmp(ME.identifier,'nhpulseCreateSyntheticRun:RunExists'));
    end
    report=struct('passed',true);
    fprintf('Synthetic project/run setup checks passed.\n');
end
function closeIfValid(fig)
    if isgraphics(fig), close(fig); end
end
function cancelSetup(timerObject,~)
    fig=findall(groot,'Tag','nhpulseSyntheticSetup');
    if ~isempty(fig) && isappdata(fig(1),'nhpulseSetupReady')
        stop(timerObject);
        fig(1).CloseRequestFcn(fig(1),[]);
    end
end
