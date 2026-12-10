function plan=nhpulsePlanBackup(audit,destination,varargin)
% NHPULSEPLANBACKUP Preview a non-destructive, byte-preserving snapshot.
% plan=nhpulsePlanBackup(audit,newFolder,'scope','roots','indices',1)
% Scopes: roots (complete bounded inventory), runs, artifacts (plus ancestors).
% includeExternal=false omits references outside the selected root(s).
% Copies are archival evidence, NOT relocated runnable projects.
    p=inputParser;
    addParameter(p,'scope','roots',@(x) ischar(x)||isstring(x));
    addParameter(p,'indices',1,@(x) isnumeric(x)&&isvector(x));
    addParameter(p,'includeExternal',false,@(x) islogical(x)&&isscalar(x));
    parse(p,varargin{:}); opts=p.Results;
    scope=validatestring(opts.scope,{'roots','runs','artifacts'});
    indices=unique(opts.indices(:)');
    validateattributes(indices,{'numeric'},{'nonempty','integer','positive'});
    roots=audit.roots; selected=[]; manifests={}; coverageRoots=roots;
    if strcmp(scope,'roots')
        validateIndex(indices,numel(roots)); coverageRoots=roots(indices);
        if ~audit.options.inventoryFiles||~audit.inventoryComplete
            error('nhpulsePlanBackup:IncompleteInventory','Refresh with a complete Folder inventory before backing up folders.');
        end
        selected=find(arrayfun(@(a) inAny(a.manifestFile,coverageRoots),audit.artifacts));
        runIndices=find(arrayfun(@(r) inAny(r.manifestFile,coverageRoots),audit.runs));
        label=sprintf('%d selected folder(s)',numel(indices));
    elseif strcmp(scope,'runs')
        validateIndex(indices,numel(audit.runs)); runIndices=indices;
        selected=[audit.runs(indices).artifactIndices];
        label=sprintf('%d selected run(s) and their registered inputs',numel(indices));
    else
        validateIndex(indices,numel(audit.artifacts)); selected=indices; queue=indices;
        while ~isempty(queue)
            current=queue(1); queue(1)=[];
            next=setdiff(audit.artifacts(current).parents,selected);
            selected=union(selected,next); queue=union(queue,next);
        end
        runIndices=find(ismember({audit.runs.manifestFile},{audit.artifacts(selected).manifestFile}));
        label=sprintf('%d selected product(s) plus %d upstream input(s)',numel(indices),numel(selected)-numel(indices));
    end
    for r=reshape(runIndices,1,[])
        manifests{end+1}=audit.runs(r).manifestFile; %#ok<AGROW>
    end
    sources=struct('source',{},'relationship',{},'category',{});
    for f=1:numel(audit.files)
        item=audit.files(f); wanted=any(ismember(item.artifactIndices,selected));
        if strcmp(scope,'roots'), wanted=wanted||inAny(item.path,coverageRoots); end
        if any(cellfun(@(m) same(item.path,m)||same(item.path,regexprep(m,'\.mat$','.json')),manifests))
            wanted=true;
        end
        if wanted, sources(end+1)=struct('source',item.path,'relationship',item.relationship,'category',item.category); end %#ok<AGROW>
    end
    % Sidecars are explicit metadata, even if created since the last audit.
    metadataRoots={};
    if strcmp(scope,'roots'), metadataRoots=coverageRoots; end
    metadataRoots=unique([metadataRoots {audit.runs(runIndices).projectRoot}],'stable');
    for r=1:numel(metadataRoots)
        for name={'display-names.json','app-session.mat'}
            file=fullfile(metadataRoots{r},'.nhpulse',name{1});
            if isfile(file)&&~any(cellfun(@(x) same(x,file),{sources.source}))
                sources(end+1)=struct('source',file,'relationship','Control metadata','category','metadata'); %#ok<AGROW>
            end
        end
    end
    destination=nhpulseStorageInternal('canonical',destination);
    validateDestination(destination,roots,{audit.files.path});
    files=struct('source',{},'relativePath',{},'bytes',{},'datenum',{},'relationship',{},'category',{});
    excluded=struct('source',{},'reason',{}); blocked={};
    if strcmp(scope,'artifacts')
        other=setdiff([audit.runs(runIndices).artifactIndices],selected);
        for a=reshape(other,1,[])
            if ~any(cellfun(@(path) same(path,audit.artifacts(a).path),{sources.source}))
                excluded(end+1)=struct('source',audit.artifacts(a).path, ...
                    'reason','Outside selected product ancestry; source manifest retained as evidence'); %#ok<AGROW>
            end
        end
    end
    for f=1:numel(sources)
        item=sources(f); source=nhpulseStorageInternal('canonical',item.source);
        if ~inAny(source,coverageRoots)&&~opts.includeExternal
            excluded(end+1)=struct('source',source,'reason','External reference omitted by choice'); %#ok<AGROW>
            if strcmp(scope,'artifacts')&&any(cellfun(@(path) same(path,source),{audit.artifacts(indices).path}))
                blocked{end+1}='The selected product itself is external. Enable external files to back it up.'; %#ok<AGROW>
            end
            continue;
        end
        matches=find(cellfun(@(r) nhpulseStorageInternal('inside',source,r),roots));
        if isempty(matches)
            [parent,name,extension]=fileparts(source);
            token=nhpulseStorageInternal('textHash',parent);
            relative=['external/' token(1:16) '/' name extension];
        else
            [~,best]=max(cellfun(@numel,roots(matches))); rootIndex=matches(best);
            relative=sprintf('data/%03d/%s',rootIndex,nhpulseStorageInternal('relative',source,roots{rootIndex}));
        end
        bytes=NaN; modified=NaN;
        if isfile(source)
            meta=dir(source); bytes=double(meta.bytes); modified=meta.datenum;
        else
            blocked{end+1}=['Required backup file missing: ' source]; %#ok<AGROW>
        end
        files(end+1)=struct('source',source,'relativePath',relative,'bytes',bytes, ...
            'datenum',modified,'relationship',item.relationship,'category',item.category); %#ok<AGROW>
    end
    relative=cellfun(@lower,{files.relativePath},'UniformOutput',false);
    if numel(unique(relative))~=numel(relative)
        error('nhpulsePlanBackup:Collision','Backup path collision; select a smaller scope or use separate snapshots.');
    end
    warnings=audit.limits;
    warnings{end+1}='Snapshots can contain sensitive subject data and local paths. Keep them outside public source repositories.';
    if any(strcmp({excluded.reason},'External reference omitted by choice'))
        warnings{end+1}='External references are omitted. This snapshot is not self-contained.';
    end
    warnings{end+1}='Stored reports/manifests retain their original paths. This is not a relocated runnable project.';
    warnings{end+1}='Pause workflow writes while backing up. Files are checked sequentially, not with a filesystem-wide atomic snapshot.';
    if ~strcmp(scope,'roots')
        warnings{end+1}='Whole source manifests are retained as evidence; they can reference products outside this selection.';
    end
    selectedStatus={audit.artifacts(selected).status};
    if any(~strcmp(selectedStatus,'current'))
        warnings{end+1}='Selection contains stale/invalid artifacts; backup verification does not validate scientific results.';
    end
    sizes=[files.bytes]; sizes(~isfinite(sizes))=0;
    targets=struct('kind',{},'id',{},'label',{},'source',{});
    for index=indices
        if strcmp(scope,'roots')
            targets(end+1)=struct('kind','root','id',roots{index},'label',audit.rootLabels{index},'source',roots{index}); %#ok<AGROW>
        elseif strcmp(scope,'runs')
            item=audit.runs(index);
            targets(end+1)=struct('kind','run','id',item.runId,'label',item.runLabel,'source',item.manifestFile); %#ok<AGROW>
        else
            item=audit.artifacts(index);
            targets(end+1)=struct('kind','artifact','id',item.artifactId,'label',item.label,'source',item.manifestFile); %#ok<AGROW>
        end
    end
    plan=struct('schema','nhpulse.backupPlan','schemaVersion',1,'createdOn',char(datetime('now')), ...
        'inventoryCreatedOn',audit.createdOn, ...
        'destination',destination,'roots',{roots},'scope',scope,'indices',indices, ...
        'scopeLabel',label,'includeExternal',opts.includeExternal,'files',files,'excluded',excluded, ...
        'blockedReasons',{blocked},'warnings',{warnings},'logicalBytes',sum(sizes), ...
        'selectedArtifacts',selected,'manifests',{manifests},'targets',targets);
end
function validateIndex(indices,count)
    if any(indices>count), error('nhpulsePlanBackup:BadSelection','Selection does not exist in this audit.'); end
end
function tf=inAny(path,roots)
    tf=any(cellfun(@(root) nhpulseStorageInternal('inside',path,root),roots));
end
function tf=same(a,b), tf=nhpulseStorageInternal('same',a,b); end
function validateDestination(destination,roots,references)
    if ~isempty(regexpi(destination,'\.partial-[0-9a-f]{8}$','once'))
        error('nhpulsePlanBackup:UnsafeDestination','The .partial-<id> suffix is reserved for incomplete snapshots. Choose another name.');
    end
    if isfolder(destination)||isfile(destination)||~isfolder(fileparts(destination))|| ...
            inAny(destination,roots)||any(cellfun(@(file) same(destination,file),references))
        error('nhpulsePlanBackup:UnsafeDestination', ...
            'Choose a NEW snapshot folder outside all inspected folders, inside an existing destination parent.');
    end
end
