function result=nhpulseQuarantine(plan,varargin)
% NHPULSEQUARANTINE Execute an explicit reviewed cleanup plan, never purge.
% result=nhpulseQuarantine(plan,'confirm',true). Originals move only after
% reference/snapshot revalidation and a durable recovery receipt is prepared.
    p=inputParser;
    addParameter(p,'confirm',false,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'progressFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    parse(p,varargin{:}); options=p.Results;
    if ~options.confirm, error('nhpulseQuarantine:ConfirmationRequired','Review the cleanup preview, then pass confirm=true.'); end
    if ~isstruct(plan)||~strcmp(plan.schema,'nhpulse.cleanupPlan')|| ...
            ~strcmp(plan.signature,nhpulseCleanupInternal('signature',plan))
        error('nhpulseQuarantine:InvalidPlan','Cleanup plan is invalid or edited; regenerate its preview.');
    end
    if ~isempty(plan.blockedReasons), error('nhpulseQuarantine:Blocked','%s',strjoin(plan.blockedReasons,newline)); end
    emit('Rechecking indexed projects and cleanup decisions...');
    audit=nhpulseAuditStorage(plan.auditRoots,'verifyContent',plan.verifyContent,'verbose',false,'progressFcn',@emit);
    indices=[];
    for k=1:numel(plan.selected)
        item=plan.selected(k);
        index=find(strcmp({audit.artifacts.manifestFile},item.manifestFile)&strcmp({audit.artifacts.artifactId},item.artifactId),1);
        if isempty(index), error('nhpulseQuarantine:Changed','Selected registrations changed. Generate a new preview.'); end
        indices(end+1)=index; %#ok<AGROW>
    end
    recheckScope='artifacts'; if strcmp(plan.scope,'projects'), recheckScope='projects'; end
    fresh=nhpulsePlanCleanup(audit,'scope',recheckScope,'indices',indices, ...
        'projectRoots',plan.projectRoots,'includeDependents',plan.includeDependents, ...
        'quarantineRoot',plan.quarantineRoot,'reason',plan.reason, ...
        'maxMetadataBytes',plan.maxMetadataBytes,'progressFcn',@emit);
    comparison=plan; comparison.scope=recheckScope;
    if ~strcmp(fresh.signature,nhpulseCleanupInternal('signature',comparison))
        error('nhpulseQuarantine:Changed','Files, references, or registrations changed since preview. Generate a new preview.');
    end
    library=plan.quarantineRoot;
    if ~isfolder(library)
        mkdir(library);
        nhpulseStorageInternal('writeJson',fullfile(library,'nhpulse-quarantine.json'), ...
            struct('schema','nhpulse.quarantineLibrary','schemaVersion',1));
    end
    if ~isfile(fullfile(library,'.gitignore'))
        fid=fopen(fullfile(library,'.gitignore'),'w');
        if fid<0, error('nhpulseQuarantine:WriteFailed','Cannot write the quarantine privacy guard.'); end
        closeGuard=onCleanup(@() fclose(fid)); fprintf(fid,'# Private generated quarantine data and receipts\n*\n'); clear closeGuard;
    end
    lock=nhpulseCleanupInternal('lock',library); %#ok<NASGU>
    id=char(java.util.UUID.randomUUID()); entry=fullfile(library,id); mkdir(entry);
    sourceRoots=unique({audit.artifacts(plan.selectedIndices).nameRoot},'stable');
    if strcmp(plan.scope,'projects'), sourceRoots=plan.projectRoots; end
    receipt=struct('schema','nhpulse.quarantineEntry','schemaVersion',1,'id',id, ...
        'status','preparing','createdOn',char(datetime('now')),'reason',plan.reason, ...
        'scope',plan.scope,'sourceRoots',{sourceRoots},'auditRoots',{plan.auditRoots}, ...
        'selected',plan.selected,'warnings',{plan.warnings},'failure','', ...
        'files',struct('source',{},'relativePath',{},'sha256',{}), ...
        'directories',struct('source',{},'relativePath',{}), ...
        'metadata',struct('source',{},'beforePath',{},'beforeHash',{},'afterPath',{},'afterHash',{}), ...
        'managedFiles',struct('relativePath',{},'sha256',{}));
    saveReceipt();
    try
        moving=plan.files(strcmp({plan.files.action},'quarantine'));
        for k=1:numel(plan.projectRoots)
            receipt.directories(end+1)=struct('source',plan.projectRoots{k}, ...
                'relativePath',sprintf('payload/projects/%03d',k));
        end
        for k=1:numel(moving)
            item=moving(k); meta=dir(item.source);
            if ~isscalar(meta)||meta.bytes~=item.bytes||meta.datenum~=item.datenum
                error('nhpulseQuarantine:Changed','File changed since preview: %s',item.source);
            end
            relative='';
            for d=1:numel(receipt.directories)
                directory=receipt.directories(d);
                if inside(item.source,directory.source)
                    relative=[directory.relativePath '/' nhpulseStorageInternal('relative',item.source,directory.source)]; break;
                end
            end
            if isempty(relative)
                [~,stem,ext]=fileparts(item.source); relative=sprintf('payload/files/%05d/%s%s',k,stem,ext);
            end
            emit(sprintf('Fingerprinting quarantine file %d/%d: %s',k,numel(moving),item.source));
            hash=nhpulseStorageInternal('hash',item.source);
            receipt.files(end+1)=struct('source',item.source,'relativePath',relative,'sha256',hash);
            receipt.managedFiles(end+1)=struct('relativePath',relative,'sha256',hash);
        end
        if ~strcmp(plan.scope,'projects')
            for m=1:numel(plan.manifests)
                source=plan.manifests{m}; original=nhpulseLoadManifest(source);
                ids={plan.selected(strcmp({plan.selected.manifestFile},source)).artifactId};
                original.artifacts(ismember({original.artifacts.artifactId},ids))=[];
                base=fullfile(entry,'metadata',sprintf('%03d',m),'after','nhpulse-manifest');
                parent=fileparts(base); if ~isfolder(parent), mkdir(parent); end
                prepared=nhpulseSaveManifest(original,base);
                for field={'mat','json'}
                    relative=nhpulseStorageInternal('relative',prepared.(field{1}),entry);
                    receipt.managedFiles(end+1)=struct('relativePath',relative, ...
                        'sha256',nhpulseStorageInternal('hash',prepared.(field{1})));
                end
                for ext={'.mat','.json'}
                    active=regexprep(source,'\.mat$',ext{1});
                    if ~isfile(active), continue; end
                    before=sprintf('metadata/%03d/before/nhpulse-manifest%s',m,ext{1});
                    hash=nhpulseCleanupInternal('copyNew',active,fullfile(entry,strrep(before,'/',filesep)));
                    after=nhpulseStorageInternal('relative',prepared.(ext{1}(2:end)),entry);
                    afterHash=nhpulseStorageInternal('hash',fullfile(entry,strrep(after,'/',filesep)));
                    receipt.metadata(end+1)=struct('source',active,'beforePath',before,'beforeHash',hash,'afterPath',after,'afterHash',afterHash);
                    receipt.managedFiles(end+1)=struct('relativePath',before,'sha256',hash);
                end
            end
        end
        % All backups and expected post-write hashes are durable before the
        % first source move. An interruption can be recovered with Restore.
        receipt.status='quarantining'; saveReceipt();
        verifyGuards(plan.guards);
        for d=1:numel(receipt.directories)
            directory=receipt.directories(d); target=payload(directory.relativePath);
            expected={receipt.files(arrayfun(@(f) inside(f.source,directory.source),receipt.files)).source};
            actual=nhpulseCleanupInternal('inventory',directory.source);
            if ~isequal(sort(expected),sort(actual)), error('nhpulseQuarantine:Changed','Project inventory changed since preview.'); end
            ensureParent(target); emit(['Quarantining project: ' directory.source]);
            nhpulseCleanupInternal('moveLocal',directory.source,target);
        end
        for k=1:numel(receipt.files)
            item=receipt.files(k); target=payload(item.relativePath);
            inDirectory=any(arrayfun(@(d) inside(item.source,d.source),receipt.directories));
            if ~inDirectory
                nhpulseCleanupInternal('assertFile',item,item.source); ensureParent(target);
                emit(['Quarantining artifact file: ' item.source]);
                nhpulseCleanupInternal('moveLocal',item.source,target);
            end
            nhpulseCleanupInternal('assertFile',item,target);
        end
        for m=1:numel(receipt.metadata)
            item=receipt.metadata(m);
            assertHash(item.source,item.beforeHash);
            emit(['Updating active registrations: ' item.source]);
            assertHash(item.source,item.beforeHash);
            nhpulseCleanupInternal('replace',payload(item.afterPath),item.source);
            assertHash(item.source,item.afterHash);
        end
        receipt.status='quarantined'; receipt.completedOn=char(datetime('now')); saveReceipt();
    catch err
        receipt.status='incomplete'; receipt.failure=err.message;
        saveReceipt();
        wrapped=MException('nhpulseQuarantine:Incomplete', ...
            'Quarantine stopped. No permanent deletion occurred. Use Restore to recover moved files: %s\n%s',entry,err.message);
        throw(addCause(wrapped,err));
    end
    result=struct('folder',entry,'receiptFile',fullfile(entry,'nhpulse-quarantine-entry.json'), ...
        'status',receipt.status,'fileCount',numel(receipt.files));
    function emit(message), if ~isempty(options.progressFcn), options.progressFcn(message); end; end
    function saveReceipt(), nhpulseCleanupInternal('save',entry,receipt); end
    function path=payload(relative), path=nhpulseCleanupInternal('payload',entry,relative); end
end
function verifyGuards(guards)
    for k=1:numel(guards), assertHash(guards(k).path,guards(k).sha256); end
end
function assertHash(path,hash)
    if ~isfile(path)||~strcmp(nhpulseStorageInternal('hash',path),hash), error('nhpulseQuarantine:Changed','Changed file: %s',path); end
end
function ensureParent(path), if ~isfolder(fileparts(path)), mkdir(fileparts(path)); end; end
function value=inside(path,root), value=nhpulseStorageInternal('inside',path,root); end
