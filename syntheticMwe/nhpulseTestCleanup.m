function report=nhpulseTestCleanup(varargin)
% NHPULSETESTCLEANUP Tiny lifecycle fixtures; never operate on user outputs.
    p=inputParser;
    addParameter(p,'testGui',true,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'screenshotFile','',@(x) ischar(x)||isstring(x));
    parse(p,varargin{:});
    root=tempname; mkdir(root); cleanup=onCleanup(@() removeFixture(root));
    raw=fullfile(root,'raw'); mkdir(raw); anatomy=fullfile(raw,'T1.nii'); bytes(anatomy,1:32);
    first=fullfile(root,'first'); second=fullfile(root,'second');
    [m1,skin,design,companion]=makeProject(first,anatomy);
    [m2,~,~,~]=makeProject(second,anatomy,skin);
    library=fullfile(root,'.nhpulse-quarantine');
    audit=nhpulseAuditStorage({first,second},'verifyContent',true,'verbose',false);
    index=find(strcmp({audit.artifacts.manifestFile},m1)&strcmp({audit.artifacts.artifactId},'skin'));
    plan=nhpulsePlanCleanup(audit,'indices',index,'quarantineRoot',library);
    assert(isempty(plan.blockedReasons),strjoin(plan.blockedReasons,newline));
    assert(numel(plan.selected)==2&&numel(plan.addedDependents)==1);
    assert(strcmp(decision(plan,skin),'keep'),'Shared primary file was eligible for removal.');
    assert(strcmp(decision(plan,design),'quarantine'));
    assert(strcmp(decision(plan,companion),'keep'),'An unregistered companion was assumed owned.');
    blocked=nhpulsePlanCleanup(audit,'indices',index,'includeDependents',false,'quarantineRoot',library);
    assert(~isempty(blocked.blockedReasons));
    reject(@() nhpulseQuarantine(plan),'nhpulseQuarantine:ConfirmationRequired');
    before1=readBytes(m1); before2=readBytes(m2);
    quarantined=nhpulseQuarantine(plan,'confirm',true);
    assert(~isfile(design)&&isfile(skin)&&isfile(anatomy)&&isfile(companion));
    active=nhpulseLoadManifest(m1); assert(numel(active.artifacts)==1);
    assert(isequal(before2,readBytes(m2)),'Cleanup modified a retained project.');
    restore=nhpulsePlanQuarantineAction(quarantined.folder,'restore'); assert(isempty(restore.blockedReasons));
    bytes(design,99); collision=nhpulsePlanQuarantineAction(quarantined.folder,'restore');
    assert(~isempty(collision.blockedReasons)); delete(design);
    nhpulseRestoreQuarantine(quarantined.folder,'confirm',true);
    assert(isfile(design)&&isequal(before1,readBytes(m1)));
    reject(@() nhpulsePurgeQuarantine(quarantined.folder,'confirm',true),'nhpulsePurgeQuarantine:ConfirmationRequired');
    nhpulsePurgeQuarantine(quarantined.folder,'confirm',true,'confirmationText','DELETE');
    assert(isfile(design)&&isfile(anatomy),'Purge touched active/restored files.');
    % Snapshot changes require a new preview, not a silent updated decision.
    audit=nhpulseAuditStorage({first,second},'verifyContent',true,'verbose',false);
    leaf=find(strcmp({audit.artifacts.manifestFile},m1)&strcmp({audit.artifacts.artifactId},'design'));
    plan=nhpulsePlanCleanup(audit,'indices',leaf,'quarantineRoot',library);
    out=struct('sourceFile',skin,'companionFile',companion,'changed',true); save(design,'out');
    reject(@() nhpulseQuarantine(plan,'confirm',true),'nhpulseQuarantine:Changed');
    audit=nhpulseAuditStorage({first,second},'verifyContent',true,'verbose',false);
    stale=nhpulsePlanCleanup(audit,'scope','stale','quarantineRoot',library);
    assert(numel(stale.selected)==1&&strcmp(stale.selected.artifactId,'design'));
    % Inject cancellation after files have moved but before metadata updates.
    caught=false;
    try, nhpulseQuarantine(stale,'confirm',true,'progressFcn',@interruptMetadata);
    catch err, caught=strcmp(err.identifier,'nhpulseQuarantine:Incomplete'); end
    assert(caught);
    entries=nhpulseListQuarantine(library); unfinished=entries(strcmp({entries.status},'incomplete'));
    assert(numel(unfinished)==1);
    nhpulseRestoreQuarantine(unfinished.folder,'confirm',true);
    assert(isfile(design)&&isequal(before1,readBytes(m1)));
    % Manifest edits after cleanup prevent restore from clobbering new work.
    audit=nhpulseAuditStorage({first,second},'verbose',false);
    leaf=find(strcmp({audit.artifacts.manifestFile},m1)&strcmp({audit.artifacts.artifactId},'design'));
    plan=nhpulsePlanCleanup(audit,'indices',leaf,'quarantineRoot',library);
    result=nhpulseQuarantine(plan,'confirm',true);
    current=readBytes(m1); changed=nhpulseLoadManifest(m1); changed.runLabel='New work'; nhpulseSaveManifest(changed,m1);
    assert(~isempty(nhpulsePlanQuarantineAction(result.folder,'restore').blockedReasons));
    bytes(m1,current); % Restore the fixture's exact pre-edit bytes.
    % An injected file blocks recursive/unlisted deletion.
    unknown=fullfile(result.folder,'unexpected.txt'); bytes(unknown,1:4);
    assert(~isempty(nhpulsePlanQuarantineAction(result.folder,'purge').blockedReasons)); delete(unknown);
    purge=nhpulsePlanQuarantineAction(result.folder,'purge'); assert(isempty(purge.blockedReasons));
    receiptFile=fullfile(result.folder,'nhpulse-quarantine-entry.json');
    originalReceipt=readBytes(receiptFile); receipt=jsondecode(fileread(receiptFile));
    payload=fullfile(result.folder,strrep(receipt.files(1).relativePath,'/',filesep));
    originalPayload=readBytes(payload); bytes(payload,77);
    assert(~isempty(nhpulsePlanQuarantineAction(result.folder,'purge').blockedReasons));
    bytes(payload,originalPayload);
    receipt.managedFiles(1).relativePath='payload/../../outside.bin';
    writeJson(receiptFile,receipt);
    reject(@() nhpulsePlanQuarantineAction(result.folder,'purge'),'nhpulseCleanup:BadReceipt');
    bytes(receiptFile,originalReceipt);
    nhpulsePurgeQuarantine(result.folder,'confirm',true,'confirmationText','DELETE');
    assert(~isfile(design)&&isfile(skin)&&isfile(anatomy));
    % Whole-project cleanup is blocked when an outside project uses its data.
    audit=nhpulseAuditStorage({first,second},'verbose',false);
    whole=nhpulsePlanCleanup(audit,'scope','projects','projectRoots',{first},'quarantineRoot',library);
    assert(~isempty(whole.blockedReasons));
    third=fullfile(root,'third'); [m3,~,~,~]=makeProject(third,anatomy);
    extra=fullfile(third,'unregistered.bin'); bytes(extra,1:12);
    secondReport=fullfile(second,'design.mat'); savedReport=readBytes(secondReport);
    out=struct('inputDir',third); save(secondReport,'out');
    dependentAudit=nhpulseAuditStorage({first,second,third},'verbose',false);
    dependent=nhpulsePlanCleanup(dependentAudit,'scope','projects','projectRoots',{third},'quarantineRoot',library);
    assert(~isempty(dependent.blockedReasons),'A retained input-directory reference did not protect its project.');
    out=struct('outputDir',third); save(secondReport,'out');
    outputAudit=nhpulseAuditStorage({first,second,third},'verbose',false);
    outputOnly=nhpulsePlanCleanup(outputAudit,'scope','projects','projectRoots',{third},'quarantineRoot',library);
    assert(isempty(outputOnly.blockedReasons),'An output directory was misclassified as consuming all its contents.');
    bytes(secondReport,savedReport);
    audit=nhpulseAuditStorage({first,second,third},'verbose',false);
    whole=nhpulsePlanCleanup(audit,'scope','projects','projectRoots',{third},'quarantineRoot',library);
    assert(isempty(whole.blockedReasons),strjoin(whole.blockedReasons,newline));
    result=nhpulseQuarantine(whole,'confirm',true); assert(~isfolder(third));
    opened=nhpulseOpenProject(root,'discoverLegacy',false,'verbose',false);
    assert(numel(opened.runs)==2,'Quarantine payloads were rediscovered as active projects.');
    nhpulseRestoreQuarantine(result.folder,'confirm',true);
    assert(isfile(extra)&&isfile(m3));
    % Move means verified duplicate + recoverable quarantine of the original.
    destination=fullfile(root,'moved');
    audit=nhpulseAuditStorage({first,second,third},'verbose',false);
    move=nhpulsePlanProjectMove(audit,third,destination,'displayName','Moved design');
    assert(isempty(move.blockedReasons),strjoin(move.blockedReasons,newline));
    moved=nhpulseMoveProject(move,'confirm',true);
    assert(moved.verified&&moved.sourceQuarantined&&~isfolder(third)&&isfolder(destination));
    nhpulseRestoreQuarantine(moved.quarantine.folder,'confirm',true);
    assert(isfolder(third)&&isfolder(destination));
    if p.Results.testGui
        inspector=nhpulseStorageInspector({first,second},'visible','off');
        guiCleanup=onCleanup(@() delete(inspector.Figure));
        a=inspector.GetAudit(); ids=find(strcmp({a.artifacts.artifactId},'skin'));
        inspector.SelectArtifacts(ids); assert(numel(inspector.Tree.SelectedNodes)==2);
        assert(strcmp(inspector.CleanupButton.Enable,'on'));
        assert(size(inspector.StorageTable.Data,1)==1&&strcmp(inspector.StorageTable.Data{1,1},'skin.mat'), ...
            'Multi-selection displayed an unrelated previous selection footprint.');
        if ~isempty(p.Results.screenshotFile), exportapp(inspector.Figure,char(p.Results.screenshotFile)); end
        selected=inspector.PlanCleanup();
        assert(nnz(strcmp({selected.selected.artifactId},'skin'))==2);
        assert(numel(selected.selected)>=2,'Requested artifacts were dropped from cleanup.');
        [~,preview]=nhpulsePreviewCleanup(selected,'visible','off','wait',false);
        assert(strcmp(preview.AcceptButton.Enable,'off'));
        preview.Acknowledge.Value=true; preview.Acknowledge.ValueChangedFcn([],[]);
        assert(strcmp(preview.AcceptButton.Enable,'on')); delete(preview.Figure);
        managerAudit=nhpulseAuditStorage({first,second},'verbose',false);
        leaf=find(strcmp({managerAudit.artifacts.manifestFile},m2)&strcmp({managerAudit.artifacts.artifactId},'design'));
        managerPlan=nhpulsePlanCleanup(managerAudit,'indices',leaf,'quarantineRoot',library);
        managerEntry=nhpulseQuarantine(managerPlan,'confirm',true);
        manager=nhpulseQuarantineManager(library,'visible','off');
        managerCleanup=onCleanup(@() delete(manager.Figure));
        row=find(strcmp(manager.Table.Data(:,5),managerEntry.folder),1);
        manager.Table.CellSelectionCallback(manager.Table,struct('Indices',[row 1]));
        job=timer('StartDelay',0.5,'ExecutionMode','fixedSpacing','Period',0.25,'TimerFcn',@acceptRestorePreview);
        timerCleanup=onCleanup(@() disposeTimer(job)); start(job);
        manager.RestoreButton.ButtonPushedFcn(manager.RestoreButton,[]);
        clear timerCleanup;
        assert(isfile(secondReport),'Quarantine-manager Restore did not complete.');
        clear managerCleanup;
        inspector.SelectAllStale();
        fourth=fullfile(root,'fourth'); makeProject(fourth,anatomy);
        single=nhpulseStorageInspector(fourth,'visible','off');
        singleCleanup=onCleanup(@() delete(single.Figure));
        single.Tree.SelectedNodes=single.Tree.Children(1).Children(1);
        whole=single.PlanCleanup(); entry=single.Quarantine(whole);
        assert(isempty(single.GetAudit())&&strcmp(single.QuarantineButton.Enable,'on'));
        nhpulseRestoreQuarantine(entry.folder,'confirm',true); single.Refresh();
        assert(~isempty(single.GetAudit()),'A restored project could not be reopened with Refresh.');
    end
    report=struct('passed',true,'guiTested',p.Results.testGui);
    fprintf('Cleanup/quarantine/restore/purge/move self-test: PASS\n');
end
function acceptRestorePreview(job,~)
    fig=findall(groot,'Type','figure','Name','Preview restore');
    if ~isscalar(fig)||~isappdata(fig,'accepted'), return; end
    if ~strcmp(get(fig,'WaitStatus'),'waiting'), return; end
    stop(job);
    try
        checkbox=findall(fig,'Text','I reviewed these decisions and have paused other writes to these projects.');
        checkbox.Value=true; checkbox.ValueChangedFcn(checkbox,[]);
        button=findall(fig,'Text','Restore'); button.ButtonPushedFcn(button,[]);
    catch err
        delete(fig); warning('nhpulseTestCleanup:Preview','%s',err.message);
    end
end
function disposeTimer(job)
    if isvalid(job), stop(job); delete(job); end
end
function writeJson(file,value)
    fid=fopen(file,'w'); cleanup=onCleanup(@() fclose(fid)); fprintf(fid,'%s',jsonencode(value));
end
function [manifestFile,skin,design,companion]=makeProject(root,anatomy,sharedSkin)
    mkdir(root);
    skin=fullfile(root,'skin.mat');
    if nargin>=3, skin=sharedSkin;
    else, out=struct('t1File',anatomy); save(skin,'out'); end
    companion=fullfile(root,'companion.txt'); bytes(companion,uint8('local input'));
    out=struct('sourceFile',skin,'companionFile',companion); design=fullfile(root,'design.mat'); save(design,'out');
    m=nhpulseCreateManifest(root,'Fixture','runId','test','metadata',struct('subjectId','toy'));
    [m,a]=nhpulseRegisterArtifact(m,'nhpulse.anatomy',anatomy,'artifactId','anatomy','fingerprintMode','sha256');
    [m,s]=nhpulseRegisterArtifact(m,'nhpulse.scalpModel',skin,'artifactId','skin','parents',nhpulseArtifactRef(a),'fingerprintMode','sha256');
    [m,~]=nhpulseRegisterArtifact(m,'extension.design',design,'artifactId','design','parents',nhpulseArtifactRef(s),'fingerprintMode','sha256');
    files=nhpulseSaveManifest(m); manifestFile=files.mat;
end
function interruptMetadata(message)
    if startsWith(message,'Updating active registrations:'), error('nhpulseTestCleanup:Interrupt','Injected interruption'); end
end
function value=decision(plan,path)
    value=plan.files(strcmp({plan.files.source},path)).action;
end
function reject(call,id)
    caught=false; try, call(); catch err, caught=strcmp(err.identifier,id); if ~caught, rethrow(err); end; end
    assert(caught,['Expected ' id]);
end
function bytes(file,value)
    fid=fopen(file,'wb'); assert(fid>=0); cleanup=onCleanup(@() fclose(fid)); fwrite(fid,uint8(value),'uint8');
end
function value=readBytes(file)
    fid=fopen(file,'rb'); cleanup=onCleanup(@() fclose(fid)); value=fread(fid,Inf,'*uint8');
end
function removeFixture(root)
    if startsWith(root,tempdir)&&isfolder(root), rmdir(root,'s'); end
end
