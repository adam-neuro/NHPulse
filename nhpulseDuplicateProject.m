function result=nhpulseDuplicateProject(sourceOrPlan,varargin)
% NHPULSEDUPLICATEPROJECT Make a verified, relinked, separately editable copy.
% result=nhpulseDuplicateProject(plan) executes an inspected duplicate plan.
% result=nhpulseDuplicateProject(source,newFolder,...) plans and executes.
% Originals are never edited. Incomplete work remains in .partial-<id>.
    if isstruct(sourceOrPlan)
        plan=sourceOrPlan;
    else
        if isempty(varargin), error('nhpulseDuplicateProject:DestinationRequired','Supply a new project folder.'); end
        destination=varargin{1}; varargin(1)=[];
        plan=nhpulsePlanProjectDuplicate(sourceOrPlan,destination,varargin{:});
        optionNames=varargin(1:2:end); slot=find(strcmpi(optionNames,'progressFcn'),1);
        if isempty(slot), varargin={}; else, varargin=varargin(2*slot-1:2*slot); end
    end
    p=inputParser; addParameter(p,'progressFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    parse(p,varargin{:}); progress=p.Results.progressFcn;
    lastPhase=''; lastIndex=-1;
    if ~isfield(plan,'schema')||~strcmp(plan.schema,'nhpulse.projectDuplicatePlan')|| ...
            ~isempty(plan.blockedReasons)||isempty(plan.files)
        error('nhpulseDuplicateProject:Blocked','Use an unblocked, nonempty nhpulsePlanProjectDuplicate preview.');
    end
    destination=nhpulseStorageInternal('canonical',plan.destination);
    if isfile(destination)||isfolder(destination)||~isfolder(fileparts(destination))|| ...
            nhpulseStorageInternal('inside',destination,plan.sourceRoot)|| ...
            ~isempty(regexpi(destination,'\.partial-[0-9a-f]{8}$','once'))
        error('nhpulseDuplicateProject:UnsafeDestination','Destination must still be new and outside the source project.');
    end
    for f=1:numel(plan.files)
        assertSource(plan.files(f)); target=fullfile(destination,strrep(plan.files(f).relativePath,'/',filesep));
        if ~nhpulseStorageInternal('inside',target,destination)||nhpulseStorageInternal('same',target,destination)
            error('nhpulseDuplicateProject:UnsafePlan','Invalid duplicate-relative path.');
        end
    end
    id=char(java.util.UUID.randomUUID()); staging=[destination '.partial-' id(1:8)];
    if ~java.io.File(staging).mkdir(), error('nhpulseDuplicateProject:CreateFailed','Cannot create %s.',staging); end
    mkdir(fullfile(staging,'.nhpulse')); receiptFile=fullfile(staging,'.nhpulse','duplication.json');
    receipt=struct('schema','nhpulse.projectDuplicate','schemaVersion',1,'status','incomplete', ...
        'duplicateId',id,'sourceRoot',plan.sourceRoot,'projectRoot',destination, ...
        'createdOn',char(datetime('now')),'sharedReferences',plan.sharedReferences, ...
        'warnings',{plan.warnings},'failure','','files',struct([]));
    nhpulseStorageInternal('writeJson',receiptFile,receipt);
    copied=cell(1,numel(plan.files));
    try
        done=0;
        for f=1:numel(plan.files)
            emit('copy',f,done,['Copying ' plan.files(f).relativePath]); entry=plan.files(f); assertSource(entry);
            target=staged(entry.relativePath); parent=fileparts(target); if ~isfolder(parent), mkdir(parent); end
            copied{f}=nhpulseStorageInternal('copy',entry.source,target,@(bytes) emit('copy',f,done+bytes,'Copying project bytes...'));
            assertSource(entry);
            stable=nhpulseStorageInternal('hash',entry.source,@(bytes) emit('sourceCheck',f,done+bytes,'Checking original project bytes...'));
            if ~strcmp(stable,copied{f})||~strcmp(copied{f},nhpulseStorageInternal('hash',target))
                error('nhpulseDuplicateProject:CopyMismatch','Source or copied bytes changed: %s',entry.source);
            end
            done=done+entry.bytes;
        end
        for f=1:numel(plan.files)
            emit('relink',f,plan.logicalBytes,['Relinking ' plan.files(f).relativePath]);
            nhpulseRelocateFile('rewrite',plan.files(f).source,staged(plan.files(f).relativePath),plan.mapping,plan.maxMetadataBytes);
        end
        for d=1:numel(plan.directoryReferences)
            ref=plan.directoryReferences(d); final=mapPath(ref.path);
            directory=toStaging(final); if ~isfolder(directory), mkdir(directory); end
        end
        % Manifests use new locations and new report fingerprints. Reject stale
        % sources rather than bless incompatible scientific results as current.
        manifests=cell(1,numel(plan.manifests));
        for m=1:numel(plan.manifests)
            sourceManifest=nhpulseLoadManifest(plan.manifests{m}); original=sourceManifest;
            sourceCheck=nhpulseCheckManifest(original,'verifyContent',true,'verbose',false);
            if ~sourceCheck.passed
                error('nhpulseDuplicateProject:StaleSource','Source run %s has stale/invalid artifacts. Repair it or use archival backup instead.',original.runLabel);
            end
            [sourceManifest,~]=nhpulseRelocateData('rewrite',sourceManifest, ...
                struct('file',fullfile(original.projectRoot,'project-context.mat'),'mapping',plan.mapping));
            sourceManifest.projectRoot=mapPath(original.projectRoot);
            for a=1:numel(original.artifacts)
                oldPath=nhpulseManifestInternal('resolvePath',original,original.artifacts(a));
                newPath=mapPath(oldPath); actual=toStaging(newPath);
                [stored,relative]=nhpulseManifestInternal('storePath',newPath,sourceManifest.projectRoot);
                sourceManifest.artifacts(a).path=stored; sourceManifest.artifacts(a).pathIsRelative=relative;
                sourceManifest.artifacts(a).contentFingerprint=nhpulseManifestInternal('fingerprint',actual,original.artifacts(a).contentFingerprint.algorithm);
            end
            for a=1:numel(sourceManifest.artifacts)
                for r=1:numel(sourceManifest.artifacts(a).parents)
                    match=find(strcmp({sourceManifest.artifacts.artifactId},sourceManifest.artifacts(a).parents(r).artifactId),1);
                    sourceManifest.artifacts(a).parents(r).recordedFingerprint=sourceManifest.artifacts(match).contentFingerprint;
                end
            end
            sourceManifest.metadata.duplicatedFrom=struct('projectRoot',original.projectRoot, ...
                'manifestFile',plan.manifests{m},'duplicateId',id);
            manifests{m}=sourceManifest;
            nhpulseSaveManifest(sourceManifest,toStaging(mapPath(plan.manifests{m})));
        end
        for m=1:numel(manifests)
            checkManifest=manifests{m}; checkManifest.projectRoot=toStaging(checkManifest.projectRoot);
            for a=1:numel(checkManifest.artifacts)
                if ~checkManifest.artifacts(a).pathIsRelative
                    checkManifest.artifacts(a).path=toStaging(checkManifest.artifacts(a).path);
                end
            end
            checked=nhpulseCheckManifest(checkManifest,'verifyContent',true,'verbose',false);
            if ~checked.passed, error('nhpulseDuplicateProject:InvalidDuplicate','Relinked manifest did not pass verification.'); end
        end
        name=plan.displayName;
        if isempty(name), [~,name]=fileparts(destination); end
        receipt.displayNameAtCreation=name;
        nhpulseDisplayNames('set',staging,'project','project',name);
        listing=dir(fullfile(staging,'**','*')); listing=listing(~[listing.isdir]);
        records=struct('relativePath',{},'bytes',{},'sha256',{});
        for f=1:numel(listing)
            path=fullfile(listing(f).folder,listing(f).name);
            if nhpulseStorageInternal('same',path,receiptFile), continue; end
            emit('verify',f,plan.logicalBytes,['Verifying duplicate: ' listing(f).name]);
            records(end+1)=struct('relativePath',nhpulseStorageInternal('relative',path,staging), ...
                'bytes',listing(f).bytes,'sha256',nhpulseStorageInternal('hash',path)); %#ok<AGROW>
        end
        for f=1:numel(plan.files), assertSource(plan.files(f)); end
        emit('publish',numel(plan.files),plan.logicalBytes,'Publishing independent project...');
        receipt.status='verified'; receipt.files=records;
        nhpulseStorageInternal('writeJson',receiptFile,receipt);
        nhpulseStorageInternal('moveNew',staging,destination);
    catch err
        receipt.status='incomplete'; receipt.failure=err.message;
        try, nhpulseStorageInternal('writeJson',receiptFile,receipt); catch, end
        wrapped=MException('nhpulseDuplicateProject:Incomplete', ...
            'Duplicate not published; original files were not modified. Partial copy: %s\n%s',staging,err.message);
        throw(addCause(wrapped,err));
    end
    result=struct('projectRoot',destination,'verified',true,'fileCount',numel(receipt.files), ...
        'receiptFile',fullfile(destination,'.nhpulse','duplication.json'), ...
        'manifestFiles',{cellfun(@(file) mapPath(file),plan.manifests,'UniformOutput',false)});
    function path=staged(relative), path=fullfile(staging,strrep(relative,'/',filesep)); end
    function path=toStaging(final)
        if nhpulseStorageInternal('same',final,destination), path=staging;
        else, path=staged(nhpulseStorageInternal('relative',final,destination)); end
    end
    function target=mapPath(path)
        path=nhpulseStorageInternal('canonical',path);
        index=find(cellfun(@(file) nhpulseStorageInternal('same',file,path),{plan.files.source}),1);
        if ~isempty(index), target=fullfile(destination,strrep(plan.files(index).relativePath,'/',filesep)); return; end
        for k=1:numel(plan.mapping)
            if nhpulseStorageInternal('inside',path,plan.mapping(k).source)
                if nhpulseStorageInternal('same',path,plan.mapping(k).source), target=plan.mapping(k).destination;
                else, target=fullfile(plan.mapping(k).destination,strrep(nhpulseStorageInternal('relative',path,plan.mapping(k).source),'/',filesep)); end
                return;
            end
        end
        error('nhpulseDuplicateProject:UnplannedReference','Unplanned reference: %s',path);
    end
    function emit(phase,index,bytes,message)
        if ~isempty(progress), progress(struct('phase',phase,'fileIndex',index,'fileCount',numel(plan.files), ...
                'bytesDone',bytes,'totalBytes',plan.logicalBytes,'message',message));
        else
            group=phase; if strcmp(phase,'sourceCheck'), group='copy'; end
            if ~strcmp(group,lastPhase)||index>=lastIndex+25
                fprintf('Duplicate project | %s | %d/%d: %s\n',group,index,numel(plan.files),message);
                lastPhase=group; lastIndex=index;
            end
        end
    end
end
function assertSource(entry)
    if ~isfile(entry.source), error('nhpulseDuplicateProject:SourceChanged','Source missing: %s',entry.source); end
    meta=dir(entry.source);
    if meta.bytes~=entry.bytes||meta.datenum~=entry.datenum
        error('nhpulseDuplicateProject:SourceChanged','Source changed after preview: %s',entry.source);
    end
end
