function report = nhpulseTestAppSession()
% NHPULSETESTAPPSESSION Verify reopen, project isolation, and missing choices.
    root = tempname;
    mkdir(root);
    cleanup = onCleanup(@() rmdir(root,'s'));
    projectA = fullfile(root,'A'); projectB = fullfile(root,'B');
    mkdir(projectA); mkdir(projectB);
    fixture(projectA,'first','SubjectA');
    fixture(projectA,'second','SubjectB');
    previousFolder = pwd;
    restoreFolder = onCleanup(@() cd(previousFolder));
    cd(root);
    context = nhpulseCreateProjectContext('A','first');
    assert(strcmp(context.projectRoot,projectA));
    app = nhpulseApp('A','visible','off','discoverLegacy','never');
    windowCleanup = onCleanup(@() closeIfValid(app.Figure));
    assert(strcmp(app.ProjectField.Value,projectA));
    app.SubjectDropDown.Value = 'SubjectB';
    app.SubjectDropDown.ValueChangedFcn([],[]);
    chooseStage(app,'Printable crop');
    advanced = struct('exampleVector',[1 2 3],'exampleFlag',true);
    app.SetStageSettings('crop',struct('skinMaxFaces',2450, ...
        'engineOptions',advanced),'detailed');
    app.SetStageSettings('design',struct('confirmStageLaunches',false));
    close(app.Figure);
    clear windowCleanup;
    app = nhpulseApp(projectA,'visible','off','discoverLegacy','never');
    windowCleanup = onCleanup(@() closeIfValid(app.Figure));
    assert(strcmp(app.SubjectDropDown.Value,'SubjectB'));
    assert(contains(app.RunDropDown.Value,'second'));
    assert(startsWith(app.WorkflowList.Value,'Printable crop'));
    assert(app.Figure.UserData.stageConfigs.crop.skinMaxFaces==2450);
    assert(isequal(app.Figure.UserData.stageConfigs.crop.engineOptions,advanced));
    assert(~app.Figure.UserData.stageConfigs.design.confirmStageLaunches);
    assert(strcmp(app.SettingsButton.Text,'Settings: detailed'));
    app.ProjectField.Value = projectB;
    % Refresh is a public callback; a changed root loads that project's session.
    app.RefreshButton.ButtonPushedFcn([],[]);
    assert(isempty(fieldnames(app.Figure.UserData.stageConfigs)));
    app.ProjectField.Value = projectA;
    app.RefreshButton.ButtonPushedFcn([],[]);
    assert(app.Figure.UserData.stageConfigs.crop.skinMaxFaces==2450);
    close(app.Figure); clear windowCleanup;
    session = nhpulseAppSession('load',projectA);
    assert(~contains(session.selection.manifestFile,projectA), ...
        'Session saved an absolute manifest location.');
    session.selection.runId = 'no-longer-present';
    session.selection.subject = 'no-longer-present';
    session.selection.workflowKey = 'future-stage';
    nhpulseAppSession('save',projectA,session);
    app = nhpulseApp(projectA,'visible','off','discoverLegacy','never');
    windowCleanup = onCleanup(@() closeIfValid(app.Figure));
    assert(~isempty(app.Figure.UserData.project));
    assert(strcmp(app.SubjectDropDown.Value,'All subjects'));
    close(app.Figure); clear windowCleanup;
    stateFile = fullfile(projectA,'.nhpulse','app-session.mat');
    bytesBefore = fileread(stateFile);
    app = nhpulseApp(projectA,'visible','off','persistSession',false, ...
        'discoverLegacy','never');
    windowCleanup = onCleanup(@() closeIfValid(app.Figure));
    app.SetStageSettings('crop',struct('skinMaxFaces',999));
    close(app.Figure); clear windowCleanup;
    assert(strcmp(fileread(stateFile),bytesBefore),'Opt-out modified session storage.');
    fid = fopen(stateFile,'w'); fprintf(fid,'damaged file'); fclose(fid);
    app = nhpulseApp(projectA,'visible','off','discoverLegacy','never');
    windowCleanup = onCleanup(@() closeIfValid(app.Figure));
    assert(~isempty(app.Figure.UserData.project));
    assert(~app.Figure.UserData.sessionSaveAllowed);
    close(app.Figure); clear windowCleanup;
    assert(strcmp(fileread(stateFile),'damaged file'), ...
        'Loading a damaged session silently overwrote it.');
    app = nhpulseApp('missing-project','visible','off','discoverLegacy','never');
    windowCleanup = onCleanup(@() closeIfValid(app.Figure));
    assert(startsWith(app.StatusLabel.Text,'Open failed:'));
    assert(contains(app.StatusLabel.Text,fullfile(root,'missing-project')));
    close(app.Figure); clear windowCleanup;
    clear restoreFolder;
    report = struct('passed',true);
    fprintf('Application session checks passed.\n');
end

function fixture(root,id,subject)
    path = fullfile(root,[id '.nii']);
    fid = fopen(path,'w'); fwrite(fid,uint8(1:8)); fclose(fid);
    nhpulseRecordArtifact(root,id,'anatomy','nhpulse.anatomy',path, ...
        'runMetadata',struct('subjectId',subject),'fingerprintMode','metadata');
end

function chooseStage(app,name)
    idx = find(startsWith(app.WorkflowList.Items,name),1);
    app.WorkflowList.Value = app.WorkflowList.Items{idx};
    app.WorkflowList.ValueChangedFcn([],[]);
end

function closeIfValid(fig)
    if isgraphics(fig), close(fig); end
end
