function report=nhpulseTestStorageInspector(varargin)
% NHPULSETESTSTORAGEINSPECTOR Tiny file/graph fixtures; no solvers or anatomy.
    p=inputParser;
    addParameter(p,'testGui',true,@(x) islogical(x)&&isscalar(x));
    parse(p,varargin{:});
    folder=tempname; mkdir(folder); cleanup=onCleanup(@() removeFixture(folder));
    a=fullfile(folder,'projectA'); b=fullfile(folder,'projectB');
    external=fullfile(folder,'sourceData'); mkdir(a); mkdir(b); mkdir(external);
    source=fullfile(external,'T1.nii'); writeBytes(source,1:16);
    writeBytes(fullfile(external,'unrelated.bin'),1:23);
    out=struct('t1File',source,'leadFieldResultMat',fullfile(a,'solver-result.mat'), ...
        'roastOptionsMat',fullfile(a,'missing-options.mat'));
    request=fullfile(a,'leadField-request.mat'); save(request,'out');
    writeBytes(out.leadFieldResultMat,1:31);
    writeBytes(fullfile(a,'unregistered.bin'),1:9);
    m=nhpulseCreateManifest(a,'First design','runId','first', ...
        'metadata',struct('subjectId','Subject A'));
    [m,anatomy]=nhpulseRegisterArtifact(m,'nhpulse.anatomy',source, ...
        'artifactId','generated-anatomy-id','label','Anatomical image', ...
        'metadata',struct('artifactKey','anatomy'),'fingerprintMode','sha256');
    seg=fullfile(a,'labels.mat'); writeBytes(seg,1:8);
    [m,segmentation]=nhpulseRegisterArtifact(m,'nhpulse.segmentation',seg, ...
        'artifactId','segmentation','parents',nhpulseArtifactRef(anatomy), ...
        'fingerprintMode','sha256');
    [m,lf]=nhpulseRegisterArtifact(m,'nhpulse.leadField',request, ...
        'artifactId','lead-field','parents',nhpulseArtifactRef(segmentation), ...
        'fingerprintMode','sha256');
    child=fullfile(a,'design.mat'); writeBytes(child,1:12);
    [m,~]=nhpulseRegisterArtifact(m,'extension.design',child,'artifactId','design', ...
        'parents',[nhpulseArtifactRef(lf);nhpulseArtifactRef(segmentation)], ...
        'fingerprintMode','sha256');
    nhpulseSaveManifest(m);
    second=nhpulseCreateManifest(b,'Second design','runId','second', ...
        'metadata',struct('subjectId','Subject A'));
    [second,~]=nhpulseRegisterArtifact(second,'nhpulse.anatomy',source, ...
        'artifactId','anatomy','fingerprintMode','sha256');
    nhpulseSaveManifest(second);
    % An empty run and a legacy folder exercise empty-tree and inventory paths.
    empty=nhpulseCreateManifest(b,'Empty run','runId','empty'); nhpulseSaveManifest(empty);
    legacy=fullfile(folder,'legacy'); mkdir(legacy); writeBytes(fullfile(legacy,'cap.stl'),1:10);
    before=snapshot(folder); figuresBefore=findall(groot,'Type','figure');
    audit=nhpulseAuditStorage({a,b},'verbose',false);
    assert(numel(audit.runs)==3 && numel(audit.artifacts)==5);
    assert(numel(findall(groot,'Type','figure'))==numel(figuresBefore),'Audit opened figures.');
    keys={audit.artifacts.key}; ai=find(strcmp({audit.artifacts.artifactId},'generated-anatomy-id')); di=find(strcmp(keys,'design'));
    si=find(strcmp(keys,'segmentation')); li=find(strcmp(keys,'lead-field'));
    assert(isscalar(ai)&&strcmp(audit.artifacts(ai).key,'anatomy'));
    assert(numel(audit.artifacts(di).parents)==2);
    assert(audit.artifacts(di).primaryParent==li);
    sourceFile=find(strcmp({audit.files.path},source));
    assert(isscalar(sourceFile)&&numel(audit.files(sourceFile).artifactIndices)==3);
    assert(~any(contains({audit.files.path},'unrelated.bin')),'External directory was scanned.');
    assert(any(strcmp({audit.issues.code},'missingFile')));
    assert(nnz(strcmp({audit.files.relationship},'Unregistered'))==1);
    impact=nhpulseStorageImpact(audit,ai);
    assert(all(ismember([di si li],impact.downstream)));
    assert(numel(impact.downstream)==4,'Shared anatomy did not include the other run.');
    impact=nhpulseStorageImpact(audit,di);
    assert(all(ismember([ai si li],impact.upstream)));
    legacyAudit=nhpulseAuditStorage(legacy,'verbose',false);
    assert(isempty(legacyAudit.artifacts)&&legacyAudit.summary.unregistered==1);
    limited=nhpulseAuditStorage(a,'maxFiles',1,'verbose',false);
    assert(~limited.inventoryComplete);
    caught=false;
    try, nhpulseAuditStorage(a,'verbose',false,'progressFcn',@cancelAudit);
    catch err, caught=strcmp(err.identifier,'nhpulseTestStorageInspector:Cancel'); end
    assert(caught,'Cancellation callback was not propagated.');
    if p.Results.testGui
        app=nhpulseStorageInspector({a,b},'visible','off');
        guiCleanup=onCleanup(@() delete(app.Figure));
        app.SelectArtifact(di);
        assert(size(app.DependencyTable.Data,1)==2);
        assert(contains(app.Details.Value{1},'design'));
        references=findReferenceNodes(app.Tree);
        assert(references>=1,'Multi-parent reference leaf is missing.');
        app.Refresh();
        assert(isequal(snapshot(folder),before),'Inspector altered fixture files.');
        rejectExport(app,fullfile(a,'audit.json'));
        exportFile=fullfile(folder,'export.json'); app.ExportReport(exportFile);
        exported=jsondecode(fileread(exportFile)); assert(strcmp(exported.schema,'nhpulse.storageAudit'));
        rejectExport(app,exportFile);
        delete(exportFile); clear guiCleanup;
        app=nhpulseStorageInspector(legacy,'visible','off'); delete(app.Figure);
        % Overlapping explicit roots must not duplicate or lose run branches.
        app=nhpulseStorageInspector({folder,a},'visible','off'); delete(app.Figure);
        shell=nhpulseApp(a,'visible','off','persistSession',false,'discoverLegacy','never');
        shellCleanup=onCleanup(@() delete(shell.Figure));
        shell.StorageInspectorMenu.MenuSelectedFcn(shell.StorageInspectorMenu,[]);
        inspector=getappdata(shell.Figure,'nhpulseStorageInspector');
        assert(isstruct(inspector),'App callback did not retain its inspector handle.');
        shellAudit=inspector.GetAudit();
        assert(isstruct(shellAudit),strjoin(inspector.Footer.Value,' | '));
        assert(numel(shellAudit.runs)==1);
        delete(inspector.Figure); clear shellCleanup;
    end
    assert(isequal(snapshot(folder),before),'Read-only operations altered fixture files.');
    % A content edit is invisible to quick checks but propagates when requested.
    writeBytes(source,17:32);
    quick=nhpulseAuditStorage({a,b},'verbose',false);
    verified=nhpulseAuditStorage({a,b},'verifyContent',true,'verbose',false);
    assert(all(strcmp({quick.artifacts.status},'current')));
    assert(all(~strcmp({verified.artifacts.status},'current')));
    report=struct('passed',true,'guiTested',p.Results.testGui,'runs',numel(audit.runs), ...
        'artifacts',numel(audit.artifacts),'readOnlyVerified',true,'sharedReferenceVerified',true);
    fprintf('NHPulse storage inspector self-test: PASS\n');
end
function rejectExport(app,file)
    caught=false;
    try, app.ExportReport(file);
    catch err, caught=strcmp(err.identifier,'nhpulseStorageInspector:UnsafeExport'); end
    assert(caught,'Unsafe export was not rejected.');
end
function count=findReferenceNodes(node)
    count=0;
    for child=node.Children'
        if isstruct(child.NodeData)&&isfield(child.NodeData,'reference')&&child.NodeData.reference
            count=count+1;
        end
        count=count+findReferenceNodes(child);
    end
end
function cancelAudit(~)
    error('nhpulseTestStorageInspector:Cancel','Cancelled by test.');
end
function values=snapshot(folder)
    entries=dir(fullfile(folder,'**','*')); entries=entries(~[entries.isdir]);
    values=cell(numel(entries),4);
    for i=1:numel(entries)
        path=fullfile(entries(i).folder,entries(i).name);
        fid=fopen(path,'rb'); cleanup=onCleanup(@() fclose(fid));
        values(i,:)={path,entries(i).bytes,entries(i).datenum,fread(fid,Inf,'*uint8')};
        clear cleanup;
    end
    values=sortrows(values,1);
end
function writeBytes(path,bytes)
    fid=fopen(path,'wb'); assert(fid>=0); cleanup=onCleanup(@() fclose(fid));
    fwrite(fid,uint8(bytes),'uint8');
end
function removeFixture(folder)
    if startsWith(folder,tempdir)&&isfolder(folder), rmdir(folder,'s'); end
end
