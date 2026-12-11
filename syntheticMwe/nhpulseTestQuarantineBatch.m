function report=nhpulseTestQuarantineBatch()
% Independent bulk restore/purge, whole-batch preflight, and viewer reuse.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    a=fullfile(root,'a'); b=fullfile(root,'b');
    fileA=makeProject(a); fileB=makeProject(b);
    first=quarantineProject(a); second=quarantineProject(b);
    manager=nhpulseQuarantineManager(fileparts(first.folder),'visible','off'); guiCleanup=onCleanup(@() delete(manager.Figure));
    manager.Table.CellSelectionCallback(manager.Table,struct('Indices',[1 1;2 1;2 2]));
    planned=manager.PlanAction('restore'); assert(numel(planned.entries)==2&&isempty(planned.blockedReasons));
    reused=nhpulseQuarantineManager(fileparts(first.folder),'visible','off');
    assert(reused.Figure==manager.Figure&&numel(reused.PlanAction('restore').entries)==2, ...
        'Reopening a quarantine viewer lost its selection or created another instance.');
    % One conflict blocks the ENTIRE batch before restoring any entry.
    fid=fopen(fileA,'w'); fprintf(fid,'newer file'); fclose(fid);
    blocked=nhpulsePlanQuarantineBatch({first.folder,second.folder},'restore');
    assert(~isempty(blocked.blockedReasons));
    reject(@() nhpulseExecuteQuarantineBatch(blocked,'confirm',true),'nhpulseExecuteQuarantineBatch:Blocked');
    assert(~isfile(fileB)); delete(fileA);
    plan=nhpulsePlanQuarantineBatch({first.folder,second.folder},'restore');
    result=nhpulseExecuteQuarantineBatch(plan,'confirm',true); assert(result.passed&&result.completed==2);
    assert(isfile(fileA)&&isfile(fileB));
    plan=nhpulsePlanQuarantineBatch({first.folder,second.folder},'purge');
    reject(@() nhpulseExecuteQuarantineBatch(plan,'confirm',true),'nhpulseExecuteQuarantineBatch:ConfirmationRequired');
    result=nhpulseExecuteQuarantineBatch(plan,'confirm',true,'confirmationText','DELETE');
    assert(result.passed&&result.completed==2&&isfile(fileA)&&isfile(fileB));
    % Purge two non-restored payloads too, without touching retained inputs.
    third=quarantineProject(a); fourth=quarantineProject(b);
    plan=nhpulsePlanQuarantineBatch({third.folder,fourth.folder,first.folder},'purge');
    assert(numel(plan.skipped)==1);
    result=nhpulseExecuteQuarantineBatch(plan,'confirm',true,'confirmationText','DELETE');
    assert(result.passed&&result.completed==2&&~isfile(fileA)&&~isfile(fileB));
    % Separate leaf cleanups in the SAME run must undo in manifest-chain order,
    % even when the user selects the older entry first.
    same=fullfile(root,'same'); firstFile=makeProject(same);
    data=23; secondFile=fullfile(same,'other.mat'); save(secondFile,'data');
    mfile=fullfile(same,'manifests','test','nhpulse-manifest.mat');
    m=nhpulseLoadManifest(mfile);
    m=nhpulseRegisterArtifact(m,'extension.data',secondFile,'artifactId','other'); nhpulseSaveManifest(m);
    audit=nhpulseAuditStorage(same,'verbose',false);
    older=nhpulseQuarantine(nhpulsePlanCleanup(audit,'indices',1),'confirm',true);
    audit=nhpulseAuditStorage(same,'verbose',false);
    newer=nhpulseQuarantine(nhpulsePlanCleanup(audit,'indices',1),'confirm',true);
    plan=nhpulsePlanQuarantineBatch({older.folder,newer.folder},'restore');
    assert(isempty(plan.blockedReasons)&&strcmp(plan.entryPlans{1}.folder,newer.folder));
    result=nhpulseExecuteQuarantineBatch(plan,'confirm',true);
    assert(result.passed&&isfile(firstFile)&&isfile(secondFile));
    % Exercise the actual multi-row viewer callback, not just its backend.
    makeProject(a); makeProject(b);
    fifth=quarantineProject(a); sixth=quarantineProject(b); manager.Refresh();
    rows=[find(strcmp(manager.Table.Data(:,5),fifth.folder),1); ...
        find(strcmp(manager.Table.Data(:,5),sixth.folder),1)];
    manager.Table.CellSelectionCallback(manager.Table,struct('Indices',[rows ones(2,1)]));
    job=timer('StartDelay',0.5,'ExecutionMode','fixedSpacing','Period',0.25,'TimerFcn',@acceptRestorePreview);
    timerCleanup=onCleanup(@() disposeTimer(job)); start(job);
    manager.RestoreButton.ButtonPushedFcn(manager.RestoreButton,[]); clear timerCleanup;
    assert(isfile(fileA)&&isfile(fileB),'The bulk viewer restored only part of its selection.');
    manager.Table.CellSelectionCallback(manager.Table,struct('Indices',zeros(0,2)));
    assert(strcmp(manager.RestoreButton.Enable,'off')&&strcmp(manager.PurgeButton.Enable,'off'));
    reject(@() manager.PlanAction('purge'),'nhpulseQuarantineManager:NoSelection');
    report=struct('passed',true);
    disp('Bulk quarantine restore/purge, conflict preflight, and singleton viewer self-test: PASS');
end
function acceptRestorePreview(job,~)
    fig=findall(groot,'Type','figure','Name','Preview restore');
    if job.TasksExecuted>=120
        stop(job); delete(fig);
        warning('nhpulseTestQuarantineBatch:Timeout','Timed out waiting for a ready Restore preview.'); return;
    end
    if ~isscalar(fig)||~isappdata(fig,'accepted'), return; end
    if ~strcmp(get(fig,'WaitStatus'),'waiting'), return; end
    stop(job);
    try
        checkbox=findall(fig,'Text','I reviewed these decisions and have paused other writes to these projects.');
        checkbox.Value=true; checkbox.ValueChangedFcn(checkbox,[]);
        button=findall(fig,'Text','Restore');
        if ~strcmp(button.Enable,'on')
            areas=findall(fig,'Type','uitextarea');
            for area=reshape(areas,1,[]), disp(area.Value); end
            error('nhpulseTestQuarantineBatch:BlockedPreview','The batch Restore preview was blocked.');
        end
        button.ButtonPushedFcn(button,[]);
    catch err, delete(fig); warning('nhpulseTestQuarantineBatch:Preview','%s',err.message); end
end
function disposeTimer(job)
    if isvalid(job), stop(job); delete(job); end
end
function file=makeProject(root)
    mkdir(root); data=17; file=fullfile(root,'data.mat'); save(file,'data');
    m=nhpulseCreateManifest(root,'Batch fixture','runId','test');
    m=nhpulseRegisterArtifact(m,'extension.data',file,'artifactId','data'); nhpulseSaveManifest(m);
end
function result=quarantineProject(root)
    audit=nhpulseAuditStorage(root,'verbose',false);
    plan=nhpulsePlanCleanup(audit,'indices',1);
    result=nhpulseQuarantine(plan,'confirm',true);
end
function reject(call,id)
    caught=false; try, call(); catch err, caught=strcmp(err.identifier,id); if ~caught, rethrow(err); end; end
    assert(caught,['Expected ' id]);
end
