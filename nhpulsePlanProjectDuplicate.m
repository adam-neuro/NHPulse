function plan=nhpulsePlanProjectDuplicate(sourceRoot,destination,varargin)
% NHPULSEPLANPROJECTDUPLICATE Inspect data dependencies before an editable copy.
% No copies/writes. External FILE references are copied; directories are not
% recursively imported. Software paths and raw dicomDir stay shared explicitly.
    p=inputParser;
    addParameter(p,'displayName','',@(x) ischar(x)||(isstring(x)&&isscalar(x)));
    addParameter(p,'maxMetadataBytes',128*1024^2,@(x) isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>0);
    addParameter(p,'maxFiles',50000,@(x) isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>=1);
    addParameter(p,'progressFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    parse(p,varargin{:}); opts=p.Results;
    name=char(opts.displayName);
    if ~(isrow(name)||isempty(name))||numel(name)>160||any(double(name)<32)||any(double(name)==127)
        error('nhpulsePlanProjectDuplicate:InvalidName','Use a single-line display name of at most 160 characters.');
    end
    sourceRoot=nhpulseStorageInternal('canonical',sourceRoot); destination=nhpulseStorageInternal('canonical',destination);
    nhpulseStorageInternal('assertProject',sourceRoot);
    if ~isfolder(sourceRoot)||isfile(destination)||isfolder(destination)|| ...
            ~isfolder(fileparts(destination))||nhpulseStorageInternal('inside',destination,sourceRoot)|| ...
            ~isempty(regexpi(destination,'\.partial-[0-9a-f]{8}$','once'))
        error('nhpulsePlanProjectDuplicate:UnsafeDestination','Choose an existing source and a NEW sibling/outside destination folder with an existing parent.');
    end
    if isfile(fullfile(sourceRoot,'nhpulse-backup.json'))
        error('nhpulsePlanProjectDuplicate:ArchiveSource','A verified backup is not a working project. Duplicate the original project, not its archive.');
    end
    audit=nhpulseAuditStorage(sourceRoot,'verbose',false,'maxFiles',opts.maxFiles, ...
        'progressFcn',@(message) progress(message,0,0));
    if ~audit.inventoryComplete, error('nhpulsePlanProjectDuplicate:PartialInventory','A complete folder inventory is required before duplicating.'); end
    files=struct('source',{},'relativePath',{},'bytes',{},'datenum',{});
    refs=struct('path',{},'kind',{},'field',{}); blocked={};
    if any(~strcmp({audit.artifacts.status},'current'))
        blocked{end+1}='Source has stale/invalid artifacts. Repair the source run or use archive/backup instead.';
    end
    paths={}; excluded=struct('source',{},'reason',{});
    for f=1:numel(audit.files)
        item=audit.files(f);
        if isempty(item.artifactIndices)
            try, nhpulseStorageInternal('assertProject',fileparts(item.path));
            catch err
                if strcmp(err.identifier,'nhpulseStorage:NotWorkingProject')
                    excluded(end+1)=struct('source',item.path,'reason','Archive/partial payload is not part of the working copy'); %#ok<AGROW>
                    continue;
                end
                rethrow(err);
            end
        end
        paths{end+1}=item.path; %#ok<AGROW>
    end
    cursor=1;
    while cursor<=numel(paths)
        source=nhpulseStorageInternal('canonical',paths{cursor});
        if cursor>opts.maxFiles, error('nhpulsePlanProjectDuplicate:FileLimit','File limit reached while discovering dependencies.'); end
        progress(sprintf('Inspecting duplicate dependency %d: %s',cursor,source),cursor,numel(paths));
        if ~isfile(source)
            blocked{end+1}=['Registered/referenced file missing: ' source]; %#ok<AGROW>
            cursor=cursor+1; continue;
        end
        meta=dir(source); files(end+1)=struct('source',source,'relativePath','', ...
            'bytes',double(meta.bytes),'datenum',meta.datenum); %#ok<AGROW>
        try
            [~,stem,extension]=fileparts(source);
            if strcmp(stem,'nhpulse-manifest')
                if ~nhpulseStorageInternal('inside',source,sourceRoot)
                    error('nhpulsePlanProjectDuplicate:ExternalManifest','External workflow manifests require selecting their common owning project folder; they are not ordinary data files.');
                elseif strcmpi(extension,'.json')&&~isfile(fullfile(fileparts(source),'nhpulse-manifest.mat'))
                    error('nhpulsePlanProjectDuplicate:JsonOnlyManifest','A JSON-only workflow manifest needs its MAT companion before duplication.');
                end
            end
            discovered=nhpulseRelocateFile('scan',source,source,struct([]),opts.maxMetadataBytes);
            if strcmp(stem,'nhpulse-manifest')&&strcmpi(extension,'.mat')
                manifest=nhpulseLoadManifest(source);
                metadata=struct('metadata',manifest.metadata,'environment',manifest.environment);
                [~,extra]=nhpulseRelocateData('scan',metadata, ...
                    struct('file',fullfile(manifest.projectRoot,'project-context.mat'),'mapping',struct([])));
                discovered=[discovered extra];
            end
            refs=[refs discovered]; %#ok<AGROW>
            for k=1:numel(discovered)
                if strcmp(discovered(k).kind,'file')&&~any(cellfun(@(path) same(path,discovered(k).path),paths))
                    paths{end+1}=discovered(k).path; %#ok<AGROW>
                end
            end
        catch err, blocked{end+1}=[source ': ' err.message]; end %#ok<AGROW>
        cursor=cursor+1;
    end
    if any(ismember({audit.artifacts.path},{audit.runs.manifestFile}))
        blocked{end+1}='A manifest is registered as a scientific product; its fingerprint cycle cannot be relocated safely.';
    end
    % External directories are mapped, not recursively traversed. Files whose
    % paths were actually recorded retain their directory relationships.
    external={}; shared=refs(strcmp({refs.kind},'shared environment/raw input'));
    for f=1:numel(files)
        if ~nhpulseStorageInternal('inside',files(f).source,sourceRoot)
            external{end+1}=fileparts(files(f).source); %#ok<AGROW>
        end
    end
    for r=1:numel(refs)
        ref=refs(r);
        if strcmp(ref.kind,'shared environment/raw input')||nhpulseStorageInternal('inside',ref.path,sourceRoot), continue; end
        root=ref.path;
        if ~strcmp(ref.kind,'directory'), root=fileparts(root); end
        external{end+1}=root; %#ok<AGROW>
    end
    external=unique(external,'stable'); [~,order]=sort(cellfun(@numel,external));
    chosen={};
    for r=reshape(order,1,[])
        if ~any(cellfun(@(root) nhpulseStorageInternal('inside',external{r},root),chosen)), chosen{end+1}=external{r}; end %#ok<AGROW>
    end
    mapping=struct('source',sourceRoot,'destination',destination);
    for r=1:numel(chosen)
        hash=nhpulseStorageInternal('textHash',chosen{r});
        mapping(end+1)=struct('source',chosen{r},'destination',fullfile(destination,'.nhpulse','linked-data',hash(1:16))); %#ok<AGROW>
    end
    [~,order]=sort(cellfun(@numel,{mapping.source}),'descend'); mapping=mapping(order);
    for f=1:numel(files)
        target=map(files(f).source,mapping);
        files(f).relativePath=nhpulseStorageInternal('relative',target,destination);
        if strcmp(files(f).relativePath,'.nhpulse/duplication.json')
            token=nhpulseStorageInternal('hash',files(f).source);
            files(f).relativePath=['.nhpulse/duplication-history/' token '.json'];
        end
    end
    keys=cellfun(@lower,{files.relativePath},'UniformOutput',false);
    if numel(unique(keys))~=numel(keys), blocked{end+1}='Duplicate destination path collision.'; end
    warnings={'The whole owning project is copied, not just the selected run or artifact.', ...
        'Known external files are copied, including MRI volumes whose directories receive ROAST outputs.', ...
        'External directories are NOT recursively copied; unrecorded solver caches may require regeneration.', ...
        'Software paths and raw DICOM source directories remain shared references.', ...
        'Pause source workflow writes until duplication finishes. Sensitive data must stay outside public repositories.', ...
        'Serialized graphics are discarded; unsupported objects/callbacks or oversized metadata block duplication.'};
    if ~isempty(excluded), warnings{end+1}='Nested archive/partial payload files are excluded from this working-project duplicate.'; end
    if isempty(audit.runs), warnings{end+1}='No manifests: the duplicate remains a legacy/unregistered project, not an inferred workflow.'; end
    directories=refs(strcmp({refs.kind},'directory'));
    missing=refs(strcmp({refs.kind},'missing'));
    if ~isempty(missing), warnings{end+1}='Missing optional metadata references will be redirected to the duplicate, not recovered.'; end
    plan=struct('schema','nhpulse.projectDuplicatePlan','schemaVersion',1,'createdOn',char(datetime('now')), ...
        'sourceRoot',sourceRoot,'destination',destination,'displayName',char(opts.displayName), ...
        'maxMetadataBytes',opts.maxMetadataBytes,'files',files,'mapping',mapping, ...
        'manifests',{{audit.runs.manifestFile}},'sharedReferences',shared, ...
        'directoryReferences',directories,'missingReferences',missing,'excludedFiles',excluded, ...
        'warnings',{warnings},'blockedReasons',{unique(blocked,'stable')}, ...
        'logicalBytes',sum([files.bytes]),'runCount',numel(audit.runs));
    function progress(message,index,count)
        if ~isempty(opts.progressFcn)
            opts.progressFcn(struct('phase','plan','message',message,'fileIndex',index, ...
                'fileCount',count,'bytesDone',0,'totalBytes',0));
        elseif count==0||index==1||mod(index,25)==0
            fprintf('Duplicate preview: %s\n',message);
        end
    end
end
function tf=same(a,b), tf=nhpulseStorageInternal('same',a,b); end
function target=map(path,mapping)
    for k=1:numel(mapping)
        if nhpulseStorageInternal('inside',path,mapping(k).source)
            relative=nhpulseStorageInternal('relative',path,mapping(k).source);
            target=fullfile(mapping(k).destination,strrep(relative,'/',filesep)); return;
        end
    end
    error('nhpulsePlanProjectDuplicate:Unmapped','Cannot map %s.',path);
end
