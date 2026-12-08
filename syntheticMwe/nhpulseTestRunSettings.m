function report=nhpulseTestRunSettings()
% NHPULSETESTRUNSETTINGS Check design isolation and version-one migration.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    fixture(root,'first'); fixture(root,'second');
    app=nhpulseApp(root,'visible','off','discoverLegacy','never');
    windowCleanup=onCleanup(@() closeIfValid(app.Figure));
    choose(app,'first');
    app.SetStageSettings('design',struct('capMode','eegOnly','nEeg',4,'confirmStageLaunches',false));
    app.SetStageSettings('crop',struct('skinMaxFaces',2222));
    choose(app,'second');
    assert(isempty(fieldnames(app.Figure.UserData.stageConfigs)));
    app.SetStageSettings('design',struct('capMode','combined','nEeg',8));
    app.SetStageSettings('crop',struct('skinMaxFaces',3333));
    choose(app,'first');
    assert(strcmp(app.Figure.UserData.stageConfigs.design.capMode,'eegOnly'));
    assert(app.Figure.UserData.stageConfigs.crop.skinMaxFaces==2222);
    assert(~app.Figure.UserData.preferences.confirmStageLaunches);
    close(app.Figure); clear windowCleanup;
    app=nhpulseApp(root,'visible','off','discoverLegacy','never');
    windowCleanup=onCleanup(@() closeIfValid(app.Figure));
    choose(app,'second');
    assert(app.Figure.UserData.stageConfigs.crop.skinMaxFaces==3333);
    assert(strcmp(app.Figure.UserData.stageConfigs.design.capMode,'combined'));
    close(app.Figure); clear windowCleanup;
    session=struct('schemaVersion',1,'selection',struct('runId','first'), ...
        'stageConfigs',struct('crop',struct('skinMaxFaces',4444)), ...
        'stagePresets',struct('crop','guided'));
    file=fullfile(root,'.nhpulse','app-session.mat'); save(file,'session');
    app=nhpulseApp(root,'visible','off','discoverLegacy','never');
    windowCleanup=onCleanup(@() closeIfValid(app.Figure));
    assert(app.Figure.UserData.stageConfigs.crop.skinMaxFaces==4444);
    choose(app,'second');
    assert(isempty(fieldnames(app.Figure.UserData.stageConfigs)));
    close(app.Figure); clear windowCleanup;
    session=nhpulseAppSession('load',root);
    assert(session.schemaVersion==2 && numel(session.runSettings)==2);
    report=struct('passed',true);
    fprintf('Per-run settings isolation and migration checks passed.\n');
end
function fixture(root,id)
    file=fullfile(root,[id '.nii']); f=fopen(file,'w'); fwrite(f,uint8(1:20)); fclose(f);
    nhpulseRecordArtifact(root,id,'anatomy','nhpulse.anatomy',file, ...
        'runMetadata',struct('subjectId','toy'),'fingerprintMode','metadata');
end
function choose(app,id)
    index=find(contains(app.RunDropDown.Items,['[' id ']']),1);
    app.RunDropDown.Value=app.RunDropDown.Items{index};
    app.RunDropDown.ValueChangedFcn(app.RunDropDown,[]);
end
function closeIfValid(fig)
    if isgraphics(fig), close(fig); end
end
