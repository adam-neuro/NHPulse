function report=nhpulseTestStorageManagement(varargin)
% NHPULSETESTSTORAGEMANAGEMENT Names, verified snapshots, and failure fixtures.
    p=inputParser; addParameter(p,'testGui',true,@(x) islogical(x)&&isscalar(x));
    parse(p,varargin{:});
    folder=tempname; mkdir(folder); cleanup=onCleanup(@() removeFixture(folder));
    root=fullfile(folder,'project'); external=fullfile(folder,'external'); mkdir(root); mkdir(external);
    source=fullfile(external,'T1.nii'); writeBytes(source,1:24);
    writeBytes(fullfile(external,'unrelated.bin'),1:11);
    product=fullfile(root,'design.mat'); writeBytes(product,25:48);
    m=nhpulseCreateManifest(root,'Original run','runId','run-a','metadata',struct('subjectId','Subject A'));
    [m,a]=nhpulseRegisterArtifact(m,'nhpulse.anatomy',source,'artifactId','anatomy','fingerprintMode','sha256');
    [m,~]=nhpulseRegisterArtifact(m,'extension.design',product,'artifactId','design', ...
        'parents',nhpulseArtifactRef(a),'fingerprintMode','sha256');
    manifestFiles=nhpulseSaveManifest(m); originalManifest=readBytes(manifestFiles.mat);
    originalProduct=readBytes(product); originalSource=readBytes(source);
    [~,old]=nhpulseDisplayNames('get',root,'project','project');
    nhpulseDisplayNames('set',root,'project','project','Display-only project','expectedRevision',old.revision);
    reject(@() nhpulseDisplayNames('set',root,'project','project','Clobber','expectedRevision',old.revision),'nhpulseDisplayNames:Changed');
    nhpulseDisplayNames('set',root,'subject','Subject A','Display-only subject');
    nhpulseDisplayNames('set',root,'run','run-a','Display-only run');
    nhpulseDisplayNames('set',root,'artifact','run-a:design','Display-only design');
    reject(@() nhpulseDisplayNames('set',root,'run','run-a',sprintf('bad\nname')),'nhpulseDisplayNames:BadName');
    audit=nhpulseAuditStorage(root,'verbose',false); di=find(strcmp({audit.artifacts.artifactId},'design'));
    assert(strcmp(audit.rootLabels{1},'Display-only project'));
    assert(strcmp(audit.runs.runLabel,'Display-only run')&&strcmp(audit.runs.subjectLabel,'Display-only subject'));
    assert(strcmp(audit.artifacts(di).label,'Display-only design'));
    assert(all(strcmp({audit.artifacts.status},'current')));
    assert(isequal(readBytes(manifestFiles.mat),originalManifest));
    assert(isequal(readBytes(product),originalProduct)&&isequal(readBytes(source),originalSource));
    check=nhpulseCheckManifest(manifestFiles.mat,'verifyContent',true,'verbose',false); assert(check.passed);
    nhpulseDisplayNames('set',root,'artifact','run-a:design','');
    assert(isempty(nhpulseDisplayNames('get',root,'artifact','run-a:design')));
    audit=nhpulseAuditStorage(root,'verbose',false);
    plan=nhpulsePlanBackup(audit,fullfile(folder,'local-only'),'scope','runs','indices',1);
    assert(numel(plan.excluded)==1&&strcmp(plan.excluded.source,source));
    assert(~isempty(plan.files)&&isempty(plan.blockedReasons));
    reject(@() nhpulsePlanBackup(audit,fullfile(root,'nested')),'nhpulsePlanBackup:UnsafeDestination');
    plan=nhpulsePlanBackup(audit,fullfile(folder,'verified'),'scope','artifacts','indices',di,'includeExternal',true);
    assert(isempty(plan.excluded)&&numel(plan.selectedArtifacts)==2);
    result=nhpulseCreateBackup(plan,'verbose',false);
    assert(result.verified&&isfolder(result.folder));
    verification=nhpulseVerifyBackup(result.folder,'verbose',false); assert(verification.passed);
    originalFolder=pwd; restoreFolder=onCleanup(@() cd(originalFolder)); cd(folder);
    assert(strcmp(nhpulseDisplayNames('get','project','project','project'),'Display-only project'));
    verification=nhpulseVerifyBackup('verified','verbose',false); assert(verification.passed);
    clear restoreFolder;
    receipt=jsondecode(fileread(result.receiptFile));
    assert(~any(contains({receipt.files.source},'unrelated.bin')));
    assert(isequal(readBytes(manifestFiles.mat),originalManifest)&&isequal(readBytes(source),originalSource));
    assert(isequal(readBytes(product),originalProduct));
    reject(@() nhpulseCreateBackup(plan,'verbose',false),'nhpulseCreateBackup:UnsafeDestination');
    % Reverification uses only the snapshot, even if original data later change.
    writeBytes(source,49:72); verification=nhpulseVerifyBackup(result.folder,'verbose',false); assert(verification.passed);
    writeBytes(source,1:24);
    receiptFile=result.receiptFile; receipt=jsondecode(fileread(receiptFile));
    stored=fullfile(result.folder,strrep(receipt.files(1).relativePath,'/',filesep));
    original=readBytes(stored); writeBytes(stored,zeros(size(original),'uint8'));
    verification=nhpulseVerifyBackup(result.folder,'verbose',false); assert(~verification.passed);
    writeBytes(stored,original);
    copied=fullfile(folder,'copied-snapshot'); copyfile(result.folder,copied);
    verification=nhpulseVerifyBackup(copied,'verbose',false); assert(verification.passed);
    interrupted=fullfile(folder,'interrupted.partial-1234abcd'); copyfile(result.folder,interrupted);
    verification=nhpulseVerifyBackup(interrupted,'verbose',false); assert(~verification.passed&&~verification.complete);
    tampered=receipt; tampered.files(1).relativePath='data/001/../../../../outside';
    writeJson(fullfile(copied,'nhpulse-backup.json'),tampered);
    reject(@() nhpulseVerifyBackup(copied,'verbose',false),'nhpulseVerifyBackup:InvalidReceipt');
    % Failures never publish final names or remove original files.
    audit=nhpulseAuditStorage(root,'verbose',false);
    changed=nhpulsePlanBackup(audit,fullfile(folder,'source-changed'),'includeExternal',true);
    writeBytes(product,1:25);
    reject(@() nhpulseCreateBackup(changed,'verbose',false),'nhpulseCreateBackup:SourceChanged');
    assert(~isfolder(changed.destination)); writeBytes(product,originalProduct);
    audit=nhpulseAuditStorage(root,'verbose',false);
    cancelled=nhpulsePlanBackup(audit,fullfile(folder,'cancelled'));
    reject(@() nhpulseCreateBackup(cancelled,'verbose',false,'progressFcn',@cancelCopy),'nhpulseCreateBackup:Incomplete');
    assert(~isfolder(cancelled.destination)); partial=dir([cancelled.destination '.partial-*']); assert(numel(partial)==1);
    failed=jsondecode(fileread(fullfile(partial.folder,partial.name,'nhpulse-backup.json')));
    assert(strcmp(failed.status,'incomplete')&&contains(failed.failure,'test cancellation'));
    assert(isequal(readBytes(product),originalProduct)&&isequal(readBytes(manifestFiles.mat),originalManifest));
    race=nhpulsePlanBackup(audit,fullfile(folder,'destination-race')); mkdir(race.destination);
    reject(@() nhpulseCreateBackup(race,'verbose',false),'nhpulseCreateBackup:UnsafeDestination');
    lateRace=nhpulsePlanBackup(audit,fullfile(folder,'late-destination-race'));
    reject(@() nhpulseCreateBackup(lateRace,'verbose',false,'progressFcn', ...
        @(event) createConflictingDestination(event,lateRace.destination)),'nhpulseCreateBackup:Incomplete');
    assert(isequal(readBytes(fullfile(lateRace.destination,'sentinel.bin')),uint8(17)));
    limited=nhpulseAuditStorage(root,'verbose',false,'maxFiles',1);
    reject(@() nhpulsePlanBackup(limited,fullfile(folder,'partial-inventory')),'nhpulsePlanBackup:IncompleteInventory');
    legacy=fullfile(folder,'legacy'); mkdir(legacy); writeBytes(fullfile(legacy,'cap.stl'),1:8);
    legacyAudit=nhpulseAuditStorage(legacy,'verbose',false);
    legacyPlan=nhpulsePlanBackup(legacyAudit,fullfile(folder,'legacy-snapshot'));
    legacyResult=nhpulseCreateBackup(legacyPlan,'verbose',false); assert(legacyResult.verified&&legacyResult.fileCount==1);
    if p.Results.testGui
        app=nhpulseStorageInspector(root,'visible','off'); guiCleanup=onCleanup(@() delete(app.Figure));
        app.SelectArtifact(di); app.SetDisplayName('GUI design label');
        updated=app.GetAudit(); assert(strcmp(updated.artifacts(di).label,'GUI design label'));
        selected=app.Tree.SelectedNodes.NodeData;
        assert(strcmp(selected.nameKey,'run-a:design'));
        guiPlan=app.PlanBackup(fullfile(folder,'gui-snapshot'),'includeExternal',true);
        guiResult=app.CreateBackup(guiPlan); assert(guiResult.verified);
        assert(strcmp(app.BackupButton.Enable,'on')); app.SetDisplayName('GUI design label');
        shell=nhpulseApp(root,'visible','off','persistSession',false,'discoverLegacy','never');
        shellCleanup=onCleanup(@() delete(shell.Figure));
        assert(contains(shell.Figure.Name,'Display-only project'));
        assert(any(strcmp(shell.SubjectDropDown.Items,'Display-only subject')));
        assert(any(strcmp(shell.SubjectDropDown.ItemsData,'Subject A')));
        assert(any(contains(shell.RunDropDown.Items,'Display-only run')));
        assert(any(strcmp(shell.ArtifactTable.Data.Label,'GUI design label')));
        shell.SubjectDropDown.Value='Subject A'; shell.SubjectDropDown.ValueChangedFcn([],[]);
        shell.RefreshButton.ButtonPushedFcn([],[]);
        assert(strcmp(shell.SubjectDropDown.Value,'Subject A'));
        clear shellCleanup;
        [~,preview]=nhpulseBackupPreview(updated,'runs',1,fullfile(folder,'preview-only'),'visible','off','wait',false);
        previewCleanup=onCleanup(@() delete(preview.Figure));
        current=preview.GetPlan(); assert(numel(current.excluded)==1);
        preview.ExternalCheckBox.Value=true;
        preview.ExternalCheckBox.ValueChangedFcn(preview.ExternalCheckBox,[]);
        current=preview.GetPlan(); assert(isempty(current.excluded));
        preview.AcceptButton.ButtonPushedFcn(preview.AcceptButton,[]);
        assert(strcmp(preview.Figure.Visible,'off')&&~isfolder(current.destination));
        clear previewCleanup guiCleanup;
    end
    report=struct('passed',true,'guiTested',p.Results.testGui,'namesPreserveFingerprints',true, ...
        'snapshotVerified',true,'corruptionDetected',true,'cancelledNotPublished',true);
    fprintf('NHPulse display names and verified backup self-test: PASS\n');
end
function cancelCopy(event)
    if strcmp(event.phase,'copy')&&event.bytesDone>0, error('nhpulseTestStorageManagement:Cancel','test cancellation'); end
end
function createConflictingDestination(event,destination)
    if strcmp(event.phase,'finalize')
        mkdir(destination); writeBytes(fullfile(destination,'sentinel.bin'),17);
    end
end
function reject(call,identifier)
    caught=false;
    try, call(); catch err, caught=strcmp(err.identifier,identifier); if ~caught, rethrow(err); end; end
    assert(caught,['Expected error: ' identifier]);
end
function bytes=readBytes(file)
    fid=fopen(file,'rb'); assert(fid>=0); cleanup=onCleanup(@() fclose(fid)); bytes=fread(fid,Inf,'*uint8');
end
function writeBytes(file,bytes)
    fid=fopen(file,'wb'); assert(fid>=0); cleanup=onCleanup(@() fclose(fid)); fwrite(fid,uint8(bytes),'uint8');
end
function writeJson(file,value)
    fid=fopen(file,'w'); assert(fid>=0); cleanup=onCleanup(@() fclose(fid)); fprintf(fid,'%s',jsonencode(value));
end
function removeFixture(folder)
    if startsWith(folder,tempdir)&&isfolder(folder), rmdir(folder,'s'); end
end
