function plan=nhpulsePlanCleanup(audit,varargin)
% NHPULSEPLANCLEANUP Read-only artifact/run/project quarantine decisions.
% plan=nhpulsePlanCleanup(audit,'scope','artifacts','indices',[1 3])
% Scopes: artifacts, stale, runs, projects. Project scope takes projectRoots.
% includeDependents=true includes the complete downstream dependency closure.
% Individual cleanup moves only exclusively referenced, local registered files.
    p=inputParser;
    addParameter(p,'scope','artifacts',@(x) ischar(x)||isstring(x));
    addParameter(p,'indices',[],@isnumeric);
    addParameter(p,'projectRoots',{},@(x) ischar(x)||isstring(x)||iscell(x));
    addParameter(p,'includeDependents',true,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'quarantineRoot','',@(x) ischar(x)||isstring(x));
    addParameter(p,'reason','User-requested cleanup',@(x) ischar(x)||isstring(x));
    addParameter(p,'maxMetadataBytes',128*1024^2,@(x) isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>0);
    addParameter(p,'progressFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    parse(p,varargin{:}); options=p.Results;
    scope=validatestring(options.scope,{'artifacts','stale','runs','projects'});
    quarantine=char(options.quarantineRoot);
    if isempty(quarantine)
        quarantine=nhpulseCleanupInternal('defaultQuarantineRoot',audit.roots);
    end
    quarantine=canonical(quarantine);
    nhpulseCleanupInternal('quarantineRoot',quarantine,audit.roots);
    selected=unique(options.indices(:).'); projects=cellstr(options.projectRoots);
    blocked={}; warnings={ ...
        'Reference coverage is limited to indexed projects and recognized metadata. Add other project roots before cleaning shared data.', ...
        'Pause workflow computations and other writers before executing cleanup. This is not a filesystem-wide atomic snapshot.', ...
        'Quarantine is reversible; purge permanently deletes only verified, receipt-listed quarantine files.'};
    if ~audit.inventoryComplete || ~audit.options.inventoryFiles
        blocked{end+1}='A complete folder inventory is required. Enable Folder inventory and refresh.';
    end
    if any(ismember({audit.issues.code},{'manifestUnreadable','unreadableDirectory'}))
        blocked{end+1}='Resolve unreadable manifests/directories before cleanup.';
    end
    switch scope
        case 'stale'
            selected=find(~strcmp({audit.artifacts.status},'current'));
        case 'runs'
            validateIndices(selected,numel(audit.runs));
            selected=unique([audit.runs(selected).artifactIndices]);
        case 'projects'
            if isempty(projects), error('nhpulsePlanCleanup:NoProject','Specify projectRoots for whole-project cleanup.'); end
            projects=cellfun(@canonical,projects,'UniformOutput',false);
            for k=1:numel(projects)
                nhpulseCleanupInternal('projectRoot',projects{k});
                if ~any(cellfun(@(root) inside(projects{k},root),audit.roots))
                    blocked{end+1}=['Project is outside the indexed library: ' projects{k}]; %#ok<AGROW>
                end
                if ~any(arrayfun(@(r) inside(r.manifestFile,projects{k}),audit.runs))
                    blocked{end+1}=['No indexed run manifests in project: ' projects{k}]; %#ok<AGROW>
                end
            end
            for k=1:numel(projects)
                if any(cellfun(@(root) ~same(root,projects{k})&&inside(projects{k},root),projects))
                    error('nhpulsePlanCleanup:OverlappingProjects','Select disjoint project folders, not both a parent and child.');
                end
            end
            selected=find(arrayfun(@(a) any(cellfun(@(root) inside(a.manifestFile,root),projects)),audit.artifacts));
        otherwise
            validateIndices(selected,numel(audit.artifacts));
    end
    selected=reshape(selected,1,[]); requested=selected;
    queue=selected;
    while ~isempty(queue)
        next=unique([audit.artifacts(queue).children]); next=setdiff(next,selected);
        if isempty(next), break; end
        if ~options.includeDependents
            blocked{end+1}='Retained artifacts depend on this selection. Include dependents or select a leaf artifact.'; break;
        end
        selected=reshape(union(selected,next),1,[]); queue=next;
    end
    if isempty(selected)&&~strcmp(scope,'projects'), blocked{end+1}='No matching artifacts selected.'; end
    ownerRoots=unique({audit.artifacts(selected).nameRoot});
    for k=1:numel(ownerRoots)
        try, nhpulseCleanupInternal('projectRoot',ownerRoots{k});
        catch err, blocked{end+1}=err.message; end %#ok<AGROW>
    end
    upstream=[]; queue=selected;
    while ~isempty(queue)
        next=setdiff(unique([audit.artifacts(queue).parents]),[selected(:).' upstream(:).']);
        upstream=reshape(union(upstream,next),1,[]); queue=next;
    end
    if strcmp(scope,'projects') && any(arrayfun(@(a) ~any(cellfun(@(root) inside(a.manifestFile,root),projects)),audit.artifacts(selected)))
        blocked{end+1}='Outside projects contain downstream dependents; quarantine those separately first.';
    end
    % Inspect actual report paths, not just filename conventions. A retained
    % artifact's recognized companions inherit its consumer identity.
    filePaths={audit.files.path}; consumers={audit.files.artifactIndices};
    protected=false(size(filePaths)); protectedRoots={}; guards=struct('path',{},'sha256',{});
    directoryConsumers=struct('path',{},'consumer',{});
    cache=containers.Map('KeyType','char','ValueType','any');
    for a=1:numel(audit.artifacts)
        pending={audit.artifacts(a).path}; seen={}; count=0;
        while ~isempty(pending)
            path=canonical(pending{end}); pending(end)=[];
            key=path; if ispc, key=lower(key); end
            if any(strcmp(seen,key)), continue; end
            seen{end+1}=key; count=count+1; %#ok<AGROW>
            if count>5000, blocked{end+1}='Reference traversal limit reached; cleanup is blocked.'; break; end
            f=find(cellfun(@(value) same(path,value),filePaths),1);
            if isempty(f)
                f=numel(filePaths)+1; filePaths{f}=path; consumers{f}=a; protected(f)=false;
            else, consumers{f}=union(consumers{f},a); end
            if nhpulseSoftwareReference(path,''), protected(f)=true; continue; end
            if ~isfile(path), continue; end
            if ~isKey(cache,key)
                emit(sprintf('Checking cleanup references: %s',path));
                try
                    refs=nhpulseRelocateFile('scan',path,path,struct([]),options.maxMetadataBytes);
                    cache(key)=refs;
                    [~,~,ext]=fileparts(path);
                    if any(strcmpi(ext,{'.mat','.json','.txt','.csv','.tsv','.ini','.cfg','.geo','.pro','.m','.log'}))
                        guards(end+1)=struct('path',path,'sha256',nhpulseStorageInternal('hash',path)); %#ok<AGROW>
                    end
                catch err
                    blocked{end+1}=['Cannot verify reference coverage for ' path ': ' err.message]; %#ok<AGROW>
                    cache(key)=struct('path',{},'kind',{},'field',{});
                end
            end
            refs=cache(key);
            for r=1:numel(refs)
                ref=refs(r); refPath=canonical(ref.path);
                if strcmp(ref.kind,'shared environment/raw input')
                    protectedRoots{end+1}=refPath; %#ok<AGROW>
                    f=find(cellfun(@(value) same(refPath,value),filePaths),1);
                    if ~isempty(f), protected(f)=true; end
                elseif strcmp(ref.kind,'file')
                    pending{end+1}=refPath; %#ok<AGROW>
                elseif strcmp(ref.kind,'directory') && ~ismember(a,selected) && ...
                        isempty(regexpi(ref.field,'(^|\.)(outputDir|outputRoot|saveDir|qcDir|figureDir|figDir|workDir|workingDir|projectRoot)$','once'))
                    % Unknown/read directories can consume any child. Merely
                    % recording an output location does not claim its contents.
                    directoryConsumers(end+1)=struct('path',refPath,'consumer',a); %#ok<AGROW>
                end
            end
        end
    end
    manifests=unique({audit.artifacts(selected).manifestFile},'stable');
    if strcmp(scope,'projects')
        manifests=unique([manifests {audit.runs(arrayfun(@(r) any(cellfun(@(root) inside(r.manifestFile,root),projects)),audit.runs)).manifestFile}],'stable');
    end
    for k=1:numel(audit.runs)
        path=audit.runs(k).manifestFile;
        guards(end+1)=struct('path',path,'sha256',nhpulseStorageInternal('hash',path)); %#ok<AGROW>
        json=regexprep(path,'\.mat$','.json');
        if isfile(json), guards(end+1)=struct('path',json,'sha256',nhpulseStorageInternal('hash',json)); end %#ok<AGROW>
    end
    files=struct('source',{},'action',{},'reason',{},'bytes',{},'datenum',{});
    for f=1:numel(filePaths)
        path=filePaths{f}; refs=consumers{f};
        for d=1:numel(directoryConsumers)
            if inside(path,directoryConsumers(d).path), refs=union(refs,directoryConsumers(d).consumer); end
        end
        inProject=strcmp(scope,'projects')&&any(cellfun(@(root) inside(path,root),projects));
        if ~inProject && ~any(ismember(refs,selected)), continue; end
        action='keep'; why='Uncertain ownership: companion/input is not a selected registered product.';
        owners=find(cellfun(@(value) same(path,value),{audit.artifacts.path}));
        control=any(cellfun(@(manifest) same(path,manifest)||same(path,regexprep(manifest,'\.mat$','.json')), ...
            {audit.runs.manifestFile}));
        if control && any(ismember(owners,selected))
            blocked{end+1}=['A manifest is registered as a scientific product; explicit repair is needed: ' path]; %#ok<AGROW>
        end
        local=~isempty(owners)&&any(arrayfun(@(a) inside(path,a.nameRoot),audit.artifacts(owners)));
        if inProject
            action='quarantine'; why='Whole-project folder explicitly selected (includes unregistered local files).';
        elseif ~isempty(owners)&&all(ismember(owners,selected))&&local
            action='quarantine'; why='Selected local registered product with no retained known consumers.';
        end
        if ~isempty(setdiff(refs,selected))
            action='keep'; why='Shared: a retained indexed artifact/report references this file.';
        elseif protected(f)||nhpulseSoftwareReference(path,'')||any(cellfun(@(root) inside(path,root),protectedRoots))
            action='keep'; why='Protected software or shared environment/raw-input reference.';
        elseif ~inProject && ~local
            action='keep'; why='External or unowned input: remove its registration, preserve its bytes.';
        end
        if ~isfile(path), action='missing'; why='Already missing: registration can be quarantined, no bytes to move.'; end
        meta=dir(path); bytes=0; modified=0;
        if isscalar(meta)&&~meta.isdir, bytes=double(meta.bytes); modified=meta.datenum; end
        files(end+1)=struct('source',path,'action',action,'reason',why,'bytes',bytes,'datenum',modified); %#ok<AGROW>
        if inProject&&strcmp(action,'keep')
            blocked{end+1}=['Whole-project move is blocked by protected/shared contents: ' path]; %#ok<AGROW>
        end
    end
    % Include every inventoried local file for explicitly selected folders.
    % Missing/unknown inventory cannot authorize a recursive folder move.
    for k=1:numel(projects)
        actual=nhpulseCleanupInternal('inventory',projects{k});
        for f=1:numel(actual)
            if ~any(cellfun(@(path) same(path,actual{f}),{files.source}))
                meta=dir(actual{f});
                if any(arrayfun(@(d) inside(actual{f},d.path),directoryConsumers))
                    blocked{end+1}=['A retained project references a directory containing ' actual{f}]; %#ok<AGROW>
                end
                if nhpulseSoftwareReference(actual{f},'')||any(cellfun(@(root) inside(actual{f},root),protectedRoots))
                    blocked{end+1}=['Protected software inside selected project: ' actual{f}]; %#ok<AGROW>
                end
                files(end+1)=struct('source',actual{f},'action','quarantine', ...
                    'reason','Whole-project folder explicitly selected (unregistered local file).', ...
                    'bytes',double(meta.bytes),'datenum',meta.datenum); %#ok<AGROW>
            end
        end
    end
    selectedRecords=struct('manifestFile',{},'artifactId',{},'label',{},'status',{});
    for a=reshape(selected,1,[])
        item=audit.artifacts(a);
        selectedRecords(end+1)=struct('manifestFile',item.manifestFile,'artifactId',item.artifactId, ...
            'label',item.label,'status',item.status); %#ok<AGROW>
    end
    upstreamRecords=struct('manifestFile',{},'artifactId',{},'label',{},'status',{});
    for a=reshape(upstream,1,[])
        item=audit.artifacts(a);
        upstreamRecords(end+1)=struct('manifestFile',item.manifestFile,'artifactId',item.artifactId, ...
            'label',item.label,'status',item.status); %#ok<AGROW>
    end
    plan=struct('schema','nhpulse.cleanupPlan','schemaVersion',1, ...
        'createdOn',char(datetime('now')),'scope',scope,'auditRoots',{audit.roots}, ...
        'verifyContent',audit.options.verifyContent, ...
        'projectRoots',{projects},'quarantineRoot',quarantine,'reason',char(options.reason), ...
        'includeDependents',options.includeDependents,'maxMetadataBytes',options.maxMetadataBytes, ...
        'selected',selectedRecords,'retainedUpstream',upstreamRecords,'requestedIndices',requested,'selectedIndices',selected, ...
        'addedDependents',setdiff(selected,requested),'files',files,'manifests',{manifests}, ...
        'guards',guards,'blockedReasons',{unique(blocked,'stable')},'warnings',{warnings});
    plan.signature=nhpulseCleanupInternal('signature',plan);
    function emit(message)
        if ~isempty(options.progressFcn), options.progressFcn(message); end
    end
end
function validateIndices(values,count)
    if isempty(values), return; end
    validateattributes(values,{'numeric'},{'vector','integer','positive','<=',count});
end
function value=canonical(path), value=nhpulseStorageInternal('canonical',path); end
function value=inside(path,root)
    % Planner paths have already been canonicalized; avoid filesystem work in
    % the reference-graph inner loops.
    if ispc, path=lower(path); root=lower(root); end
    prefix=root; if ~endsWith(prefix,filesep), prefix=[prefix filesep]; end
    value=strcmp(path,root)||startsWith(path,prefix);
end
function value=same(a,b)
    if ispc, value=strcmpi(a,b); else, value=strcmp(a,b); end
end
