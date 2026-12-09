function report=nhpulseTestCancelledStageQc()
% Completed QC must be tabbed even when the following selector is cancelled.
    root=tempname; mkdir(root); folderCleanup=onCleanup(@() rmdir(root,'s'));
    value=1; scalp=fullfile(root,'scalp.mat'); save(scalp,'value');
    layout=fullfile(root,'layout.mat'); save(layout,'value');
    nhpulseRecordArtifact(root,'cancel-qc','printable-scalp','nhpulse.scalpModel',scalp);
    nhpulseRecordArtifact(root,'cancel-qc','combined-layout','nhpulse.combinedLayout',layout, ...
        'parentKeys',{'printable-scalp'});
    stub=fullfile(root,'nhpulseServicePlanRetention.m'); f=fopen(stub,'w');
    fprintf(f,'%s\n','function out=nhpulseServicePlanRetention(varargin)', ...
        'fig=acsQcFigure(''Name'',''Preflight before cancellation'',''Visible'',''on'');', ...
        'assert(strcmp(fig.Visible,''off'')); axes(''Parent'',fig); plot(1:4);', ...
        'error(''retentionTest:Canceled'',''Test cancellation after QC.'');','end');
    fclose(f);
    previousFolder=pwd; previousPath=path;
    pathCleanup=onCleanup(@() restore(previousFolder,previousPath));
    addpath(root,'-begin'); cd(root);
    app=nhpulseApp(root,'visible','off','discoverLegacy','never','persistSession',false);
    windowCleanup=onCleanup(@() delete(app.Figure));
    app.SetStageSettings('design',struct('includeImplants',false));
    index=find(startsWith(app.WorkflowList.Items,'Velcro retention  ['),1);
    app.WorkflowList.Value=app.WorkflowList.Items{index};
    app.WorkflowList.ValueChangedFcn(app.WorkflowList,[]);
    app.LaunchButton.ButtonPushedFcn(app.LaunchButton,[]);
    assert(strcmp(app.Figure.UserData.operation.status,'cancelled'));
    assert(app.Results.Count()==1);
    assert(isempty(findall(groot,'Type','figure','Name','Preflight before cancellation')));
    assert(isempty(getappdata(groot,'nhpulseDeferredQcContext')));
    report=struct('passed',true);
    disp('Cancelled-stage QC collection passed.');
    clear windowCleanup pathCleanup;
end
function restore(folder,previousPath)
    cd(folder); path(previousPath);
end
