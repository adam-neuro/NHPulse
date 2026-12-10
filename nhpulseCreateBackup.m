function result=nhpulseCreateBackup(plan,varargin)
% NHPULSECREATEBACKUP Execute an explicit backup plan without source changes.
% Copy, rehash sources, verify copied SHA-256, then publish a NEW folder.
% Failure/cancellation leaves a marked .partial-* folder, never a final backup.
    p=inputParser;
    addParameter(p,'progressFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    addParameter(p,'verbose',true,@(x) islogical(x)&&isscalar(x));
    parse(p,varargin{:}); opts=p.Results;
    if ~isstruct(plan)||~isscalar(plan)||~isfield(plan,'schema')||~strcmp(plan.schema,'nhpulse.backupPlan')
        error('nhpulseCreateBackup:InvalidPlan','Use nhpulsePlanBackup to create a preview first.');
    end
    if ~isempty(plan.blockedReasons)||isempty(plan.files)
        error('nhpulseCreateBackup:Blocked','Backup requires nonempty files with no missing required paths. Rebuild the preview.');
    end
    destination=nhpulseStorageInternal('canonical',plan.destination);
    if ~isempty(regexpi(destination,'\.partial-[0-9a-f]{8}$','once'))|| ...
            isfolder(destination)||isfile(destination)||~isfolder(fileparts(destination))|| ...
            any(cellfun(@(root) nhpulseStorageInternal('inside',destination,root),plan.roots))
        error('nhpulseCreateBackup:UnsafeDestination','Destination must remain new and outside inspected folders.');
    end
    % Validate every plan path before creating any files, including caller-edited plans.
    for f=1:numel(plan.files)
        if mod(f,25)==1, emit('preflight',f,0,'Checking source paths and preview metadata...'); end
        entry=plan.files(f); target=fullfile(destination,strrep(entry.relativePath,'/',filesep));
        if isempty(regexp(entry.relativePath,'^(data/[0-9]+/|external/[0-9a-f]+/)','once'))|| ...
                contains(entry.relativePath,'\')||any(strcmp(strsplit(entry.relativePath,'/'),'..'))|| ...
                ~nhpulseStorageInternal('inside',target,destination)
            error('nhpulseCreateBackup:UnsafePlan','Invalid destination-relative path in backup plan.');
        end
        assertSource(entry);
        if nhpulseStorageInternal('inside',entry.source,destination)
            error('nhpulseCreateBackup:UnsafePlan','Source cannot be inside the destination.');
        end
    end
    token=char(java.util.UUID.randomUUID()); staging=[destination '.partial-' token(1:8)];
    receipt=struct('schema','nhpulse.backup','schemaVersion',1,'backupId',token,'status','incomplete', ...
        'createdOn',char(datetime('now')),'plannedOn',plan.createdOn,'inventoryCreatedOn',plan.inventoryCreatedOn, ...
        'completedOn','','scopeLabel',plan.scopeLabel, ...
        'sourceRoots',{plan.roots},'excluded',plan.excluded,'warnings',{plan.warnings}, ...
        'files',plan.files,'failure','','targets',plan.targets);
    for f=1:numel(receipt.files), receipt.files(f).sha256=''; end
    if ~java.io.File(staging).mkdir(), error('nhpulseCreateBackup:CreateFailed','Could not create new staging folder: %s',staging); end
    journal=fullfile(staging,'nhpulse-backup.json');
    try
        nhpulseStorageInternal('writeJson',journal,receipt);
        completed=0;
        for f=1:numel(plan.files)
            entry=plan.files(f); assertSource(entry);
            emit('copy',f,completed,sprintf('Copying file %d/%d: %s',f,numel(plan.files),entry.relativePath));
            target=fullfile(staging,strrep(entry.relativePath,'/',filesep));
            parent=fileparts(target); if ~isfolder(parent), mkdir(parent); end
            hash=copyStream(entry.source,target,@(bytes) emit('copy',f,completed+bytes,'Copying backup bytes...'));
            assertSource(entry);
            stable=nhpulseStorageInternal('hash',entry.source,@(bytes) emit('sourceCheck',f,completed+bytes,'Rechecking source SHA-256...'));
            assertSource(entry);
            if ~strcmp(hash,stable), error('nhpulseCreateBackup:SourceChanged','Source content changed while copying: %s',entry.source); end
            receipt.files(f).sha256=hash; completed=completed+entry.bytes;
        end
        receipt.status='verifying'; nhpulseStorageInternal('writeJson',journal,receipt);
        verification=nhpulseVerifyBackup(staging,'requireComplete',false,'verbose',false,'progressFcn',opts.progressFcn);
        if ~verification.passed, error('nhpulseCreateBackup:VerificationFailed','Copied files did not pass SHA-256 verification.'); end
        for f=1:numel(plan.files), assertSource(plan.files(f)); end
        emit('finalize',numel(plan.files),plan.logicalBytes,'Publishing verified snapshot...');
        receipt.status='verified'; receipt.completedOn=char(datetime('now'));
        nhpulseStorageInternal('writeJson',journal,receipt);
        nhpulseStorageInternal('moveNew',staging,destination);
    catch err
        receipt.status='incomplete'; receipt.failure=err.message;
        try, nhpulseStorageInternal('writeJson',journal,receipt); catch, end
        wrapped=MException('nhpulseCreateBackup:Incomplete', ...
            'Backup not published. Original files were not modified by this operation. Partial snapshot: %s\n%s',staging,err.message);
        wrapped=addCause(wrapped,err); throw(wrapped);
    end
    verification.folder=destination; verification.complete=true;
    result=struct('folder',destination,'receiptFile',fullfile(destination,'nhpulse-backup.json'), ...
        'verified',true,'fileCount',numel(plan.files),'logicalBytes',plan.logicalBytes,'verification',verification);
    if opts.verbose, fprintf('Verified NHPulse snapshot: %s\n  %d files, %.0f bytes; original paths/files unchanged.\n',destination,result.fileCount,result.logicalBytes); end
    function emit(phase,index,done,message)
        if ~isempty(opts.progressFcn)
            opts.progressFcn(struct('phase',phase,'fileIndex',index,'fileCount',numel(plan.files), ...
                'bytesDone',done,'totalBytes',plan.logicalBytes,'message',message));
        end
    end
end
function assertSource(entry)
    if ~isfile(entry.source), error('nhpulseCreateBackup:SourceChanged','Source is missing: %s',entry.source); end
    meta=dir(entry.source);
    if meta.bytes~=entry.bytes||meta.datenum~=entry.datenum
        error('nhpulseCreateBackup:SourceChanged','Source changed since preview; refresh and replan: %s',entry.source);
    end
end
function hash=copyStream(source,target,progress)
    input=fopen(source,'rb');
    if input<0, error('nhpulseCreateBackup:ReadFailed','Cannot read %s.',source); end
    closeInput=onCleanup(@() fclose(input)); output=fopen(target,'wb');
    if output<0, error('nhpulseCreateBackup:WriteFailed','Cannot write %s.',target); end
    closeOutput=onCleanup(@() fclose(output)); digest=java.security.MessageDigest.getInstance('SHA-256'); done=0;
    while true
        chunk=fread(input,4*1024^2,'*uint8'); if isempty(chunk), break; end
        if fwrite(output,chunk,'uint8')~=numel(chunk), error('nhpulseCreateBackup:WriteFailed','Incomplete write to %s.',target); end
        digest.update(chunk); done=done+numel(chunk); progress(done);
    end
    [message,code]=ferror(input); if code&&~feof(input), error('nhpulseCreateBackup:ReadFailed','%s',message); end
    [message,code]=ferror(output); if code, error('nhpulseCreateBackup:WriteFailed','%s',message); end
    hash=lower(reshape(dec2hex(typecast(digest.digest(),'uint8'),2).',1,[]));
end
