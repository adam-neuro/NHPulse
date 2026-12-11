function audit=nhpulseAuditStorage(projectRoots,varargin)
% NHPULSEAUDITSTORAGE Read-only inventory of projects, dependencies, and files.
% Roots may be a folder or cell array. External directories are never scanned.
% Sizes are logical bytes per canonical path, not allocated/deduplicated bytes.
% Unregistered/unshared files are NOT classified as safe to delete.
    p=inputParser;
    addParameter(p,'inventoryFiles',true,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'verifyContent',false,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'readCompanions',true,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'maxReportBytes',8*1024^2,@(x) isnumeric(x)&&isscalar(x)&&x>0);
    addParameter(p,'maxFiles',50000,@(x) isnumeric(x)&&isscalar(x)&&x>=1);
    addParameter(p,'maxDirectories',10000,@(x) isnumeric(x)&&isscalar(x)&&x>=1);
    addParameter(p,'progressFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    addParameter(p,'verbose',true,@islogical);
    parse(p,varargin{:}); opts=p.Results;
    roots=cellstr(projectRoots); roots=cellfun(@canonical,roots,'UniformOutput',false);
    roots=unique(roots,'stable');
    if isempty(roots)||any(~cellfun(@isfolder,roots))
        error('nhpulseAuditStorage:MissingRoot','Select existing project folders.');
    end
    issues=struct('severity',{},'code',{},'artifactIndex',{},'path',{},'message',{});
    files=struct('path',{},'exists',{},'bytes',{},'location',{},'relationship',{}, ...
        'category',{},'artifactIndices',{},'evidence',{});
    artifacts=struct('label',{},'key',{},'artifactId',{},'type',{},'category',{}, ...
        'stageOrder',{},'subjectId',{},'runId',{},'runLabel',{},'manifestFile',{}, ...
        'path',{},'status',{},'messages',{},'fileIndex',{},'parents',{},'children',{},'primaryParent',{}, ...
        'defaultLabel',{},'subjectLabel',{},'nameRoot',{});
    runs=struct('subjectId',{},'runId',{},'runLabel',{},'manifestFile',{},'projectRoot',{},'artifactIndices',{}, ...
        'defaultLabel',{},'subjectLabel',{},'nameRoot',{});
    nameRoots={}; nameEntries={};
    fileMap=containers.Map('KeyType','char','ValueType','double');
    manifests={}; inventory={}; visited=containers.Map('KeyType','char','ValueType','logical');
    stack=roots; nDirectories=0; complete=true; inventoryOnly={};
    reportProgress('Finding manifests and inventorying selected folders...');
    while ~isempty(stack)
        folder=stack{end}; stack(end)=[]; resolved=canonical(folder);
        if isfile(fullfile(folder,'nhpulse-quarantine.json'))||isfile(fullfile(folder,'nhpulse-quarantine-entry.json'))
            continue;
        end
        if ~insideAny(resolved,roots)
            issue('warning','externalDirectorySkipped',0,folder,'Directory resolves outside the selected roots; not scanned.'); continue;
        end
        key=pathKey(resolved); if isKey(visited,key), continue; end
        [~,base]=fileparts(folder);
        if ~isempty(regexpi(base,'\.partial-[0-9a-f]{8}$','once'))||strcmp(base,'.nhpulse')||isfile(fullfile(folder,'nhpulse-backup.json'))
            inventoryOnly{end+1}=resolved; %#ok<AGROW>
        end
        discoverManifest=~any(cellfun(@(root) insideAny(resolved,{root}),inventoryOnly));
        visited(key)=true; nDirectories=nDirectories+1;
        if nDirectories>opts.maxDirectories
            complete=false; issue('warning','scanLimit',0,folder,'Directory limit reached; inventory is partial.'); break;
        end
        if mod(nDirectories,25)==1, reportProgress(sprintf('Scanning %d folders; %d files inventoried...',nDirectories,numel(inventory))); end
        try, entries=dir(folder);
        catch err, complete=false; issue('warning','unreadableDirectory',0,folder,err.message); continue; end
        for j=1:numel(entries)
            if mod(j,500)==0, reportProgress(sprintf('Scanning folder entries %d/%d...',j,numel(entries))); end
            e=entries(j); if ismember(e.name,{'.','..'}), continue; end
            path=fullfile(folder,e.name);
            if e.isdir
                if ~ismember(lower(e.name),{'.git','lib','node_modules','.svn'})
                    stack{end+1}=path; %#ok<AGROW>
                end
            else
                if discoverManifest&&strcmp(e.name,'nhpulse-manifest.mat'), manifests{end+1}=canonical(path); end %#ok<AGROW>
                if opts.inventoryFiles
                    if numel(inventory)>=opts.maxFiles
                        complete=false; stack={};
                        issue('warning','scanLimit',0,path,'File limit reached; inventory is partial.'); break;
                    end
                    inventory{end+1}=path; %#ok<AGROW>
                end
            end
        end
    end
    manifests=unique(manifests,'stable'); registry=nhpulseArtifactTypes();
    for m=1:numel(manifests)
        reportProgress(sprintf('Reading manifest %d/%d...',m,numel(manifests)));
        try
            manifest=nhpulseLoadManifest(manifests{m});
            check=nhpulseCheckManifest(manifest,'verifyContent',opts.verifyContent,'verbose',false);
        catch err, issue('error','manifestUnreadable',0,manifests{m},err.message); continue; end
        subject=manifest.runId;
        if isfield(manifest.metadata,'subjectId'), subject=char(manifest.metadata.subjectId); end
        nameRoot=canonical(manifest.projectRoot);
        runLabel=displayLabel(nameRoot,'run',manifest.runId,manifest.runLabel);
        subjectLabel=displayLabel(nameRoot,'subject',subject,subject);
        first=numel(artifacts); ids={manifest.artifacts.artifactId};
        for a=1:numel(manifest.artifacts)
            item=manifest.artifacts(a); key=item.artifactId;
            if isfield(item.metadata,'artifactKey'), key=char(item.metadata.artifactKey); end
            r=find(strcmp({registry.type},item.type),1); category='Other'; order=999;
            if ~isempty(r), category=registry(r).stage; order=registry(r).stageOrder; end
            label=friendlyLabel(item,key);
            if strcmp(item.label,item.type) && ~isempty(r), label=registry(r).label; end
            defaultLabel=label;
            label=displayLabel(nameRoot,'artifact',[manifest.runId ':' item.artifactId],label);
            index=numel(artifacts)+1;
            fileIndex=addFile(check.checks(a).path,index,'Registered product','manifest registration');
            artifacts(index)=struct('label',label,'key',key,'artifactId',item.artifactId, ...
                'type',item.type,'category',category,'stageOrder',order,'subjectId',subject, ...
                'runId',manifest.runId,'runLabel',runLabel,'manifestFile',manifests{m}, ...
                'path',check.checks(a).path,'status',check.checks(a).status, ...
                'messages',{check.checks(a).messages},'fileIndex',fileIndex, ...
                'parents',[],'children',[],'primaryParent',0, ...
                'defaultLabel',defaultLabel,'subjectLabel',subjectLabel,'nameRoot',nameRoot);
            files(fileIndex).category=category;
            if ~strcmp(check.checks(a).status,'current')
                issue('warning','artifactStatus',index,check.checks(a).path,strjoin(check.checks(a).messages,'; '));
            end
        end
        for a=1:numel(manifest.artifacts)
            index=first+a;
            references=manifest.artifacts(a).parents;
            for pidx=1:numel(references)
                parent=references(pidx);
                match=find(strcmp(ids,parent.artifactId),1);
                if ~isempty(match)
                    parentIndex=first+match;
                    artifacts(index).parents(end+1)=parentIndex;
                    artifacts(parentIndex).children(end+1)=index;
                end
            end
            parents=artifacts(index).parents;
            if ~isempty(parents)
                [~,best]=max([artifacts(parents).stageOrder]); artifacts(index).primaryParent=parents(best);
            end
        end
        runs(end+1)=struct('subjectId',subject,'runId',manifest.runId,'runLabel',runLabel, ...
            'manifestFile',manifests{m},'projectRoot',manifest.projectRoot, ...
            'artifactIndices',first+(1:numel(manifest.artifacts)),'defaultLabel',manifest.runLabel, ...
            'subjectLabel',subjectLabel,'nameRoot',nameRoot); %#ok<AGROW>
        addFile(manifests{m},[],'Control metadata','run manifest');
        [folder,stem]=fileparts(manifests{m}); json=fullfile(folder,[stem '.json']);
        if isfile(json), addFile(json,[],'Control metadata','manifest sidecar'); end
    end
    reportProgress('Resolving explicitly referenced companion files...');
    for a=1:numel(artifacts)
        item=artifacts(a);
        if opts.readCompanions && strcmp(item.type,'nhpulse.leadField') && isfile(item.path)
            if ~insideAny(item.path,roots)
                issue('info','externalReportNotRead',a,item.path,'External report not opened; companion coverage is incomplete.');
            else
                try
                    vars=whos('-file',item.path);
                    allowed={'out','outForSave','outToSave','report'};
                    candidates=find(ismember({vars.name},allowed)&strcmp({vars.class},'struct'));
                    if isempty(candidates)||sum([vars.bytes])>opts.maxReportBytes
                        issue('info','reportNotRead',a,item.path,'Report too large or not recognized; no matrices or arbitrary MAT files loaded.');
                    else
                        reportName=vars(candidates(1)).name;
                        data=acsLoadDataReport(item.path,reportName); value=data.(reportName);
                        fields={'leadFieldResultMat','roastOptionsMat','meshMat','readyMesh','usedElecAreaMat', ...
                            'candidateLocationsSnapshot','customLocationsFile','t1File','segMaskFile'};
                        for f=1:numel(fields)
                            name=fields{f};
                            if isfield(value,name) && (ischar(value.(name))||isstring(value.(name))) && ~isempty(value.(name))
                                role='Referenced companion';
                                if ismember(name,{'t1File','segMaskFile','customLocationsFile','candidateLocationsSnapshot'}), role='Referenced input'; end
                                companion=addFile(resolveReference(value.(name),fileparts(item.path)),a,role,['report.' name]);
                                if strcmp(files(companion).category,'Other')
                                    files(companion).category=item.category;
                                    if strcmp(name,'t1File'), files(companion).category='anatomy'; end
                                    if strcmp(name,'segMaskFile'), files(companion).category='segmentation'; end
                                end
                            end
                        end
                    end
                catch err, issue('warning','reportUnreadable',a,item.path,err.message); end
            end
        end
        % Known conventions are evidence of association, not ownership.
        if strcmp(item.type,'nhpulse.manufacturingGeometry')
            stem=regexprep(item.path,'_report\.mat$','');
            if ~strcmp(stem,item.path)
                candidates={[stem '_meshes.mat'], ...
                    [regexprep(stem,'_manufacturing$','') '_manufacturingSkinMesh.mat']};
                for c=1:numel(candidates)
                    candidate=candidates{c};
                    if isfile(candidate), addFile(candidate,a,'Possible companion','manufacturing filename convention'); end
                end
            end
        end
    end
    for i=1:numel(inventory)
        if mod(i,1000)==1, reportProgress(sprintf('Indexing inventoried file %d/%d...',i,numel(inventory))); end
        path=canonical(inventory{i});
        if ~isKey(fileMap,pathKey(path))
            role='Unregistered';
            if contains(path,[filesep '.nhpulse' filesep]), role='Control metadata'; end
            addFile(path,[],role,'selected-folder inventory');
        end
    end
    if isempty(runs)
        issue('info','noManifests',0,'','No registered runs found. Inventoried files are not assumed disposable.');
    end
    bytes=[files.bytes]; bytes=bytes(isfinite(bytes));
    inside=strcmp({files.location},'Inside scope'); allBytes=[files.bytes]; allBytes(~isfinite(allBytes))=0;
    rootLabels=cell(size(roots));
    for r=1:numel(roots)
        [~,stem,extension]=fileparts(roots{r}); fallback=[stem extension];
        if isempty(fallback), fallback=roots{r}; end
        rootLabels{r}=displayLabel(roots{r},'project','project',fallback);
    end
    audit=struct('schema','nhpulse.storageAudit','schemaVersion',1,'createdOn',char(datetime('now')), ...
        'roots',{roots},'options',rmfield(opts,'progressFcn'),'runs',runs,'artifacts',artifacts, ...
        'files',files,'issues',issues,'inventoryComplete',complete,'rootLabels',{rootLabels}, ...
        'summary',struct('runs',numel(runs),'artifacts',numel(artifacts),'files',numel(files), ...
        'logicalBytes',sum(bytes),'insideLogicalBytes',sum(allBytes(inside)), ...
        'externalLogicalBytes',sum(allBytes(~inside)), ...
        'unregistered',nnz(strcmp({files.relationship},'Unregistered'))), ...
        'limits',{{'No file ownership or deletion safety is established.', ...
        'References are limited to indexed projects and recognized reports; no external directories scanned.', ...
        'Folder inventory excludes .git, lib, node_modules and .svn directories.', ...
        'Sizes are logical bytes per canonical path; hard links, compression and cloud hydration are not assessed.'}});
    reportProgress(sprintf('Audit complete: %d runs, %d artifacts, %d unique file paths.',numel(runs),numel(artifacts),numel(files)));

    function index=addFile(path,consumers,role,evidence)
        path=canonical(path); fileKey=pathKey(path);
        if isKey(fileMap,fileKey)
            index=fileMap(fileKey);
            files(index).artifactIndices=unique([files(index).artifactIndices consumers]);
            files(index).evidence=unique([files(index).evidence {evidence}],'stable');
            if strcmp(role,'Registered product'), files(index).relationship=role; end
            return;
        end
        index=numel(files)+1; fileMap(fileKey)=index;
        exists=isfile(path); fileBytes=NaN;
        if exists
            info=dir(path); if isscalar(info), fileBytes=info.bytes; end
        else
            issue('warning','missingFile',firstOrZero(consumers),path,['Missing ' lower(role) '.']);
        end
        location='External'; if insideAny(path,roots), location='Inside scope'; end
        files(index)=struct('path',path,'exists',exists,'bytes',fileBytes,'location',location, ...
            'relationship',role,'category','Other','artifactIndices',consumers,'evidence',{{evidence}});
    end
    function issue(severity,code,index,path,message)
        issues(end+1)=struct('severity',severity,'code',code,'artifactIndex',index,'path',path,'message',message);
    end
    function reportProgress(message)
        if opts.verbose, fprintf('%s\n',message); end
        if ~isempty(opts.progressFcn), opts.progressFcn(message); end
    end
    function value=displayLabel(root,kind,key,fallback)
        value=char(fallback); slot=find(strcmp(nameRoots,root),1);
        if isempty(slot)
            slot=numel(nameRoots)+1; nameRoots{slot}=root;
            try, nameEntries{slot}=nhpulseDisplayNames('load',root);
            catch err
                nameEntries{slot}=struct('kind',{},'key',{},'name',{});
                issue('warning','displayNamesUnreadable',0,fullfile(root,'.nhpulse','display-names.json'),err.message);
            end
        end
        entries=nameEntries{slot}; match=find(strcmp({entries.kind},kind)&strcmp({entries.key},key),1);
        if ~isempty(match), value=entries(match).name; end
    end
end

function value=firstOrZero(values)
    value=0; if ~isempty(values), value=values(1); end
end
function path=resolveReference(path,folder)
    path=char(path);
    if isempty(regexp(path,'^([A-Za-z]:[\\/]|[\\/])','once')), path=fullfile(folder,path); end
end
function path=canonical(path)
    path=char(path);
    if isempty(regexp(path,'^([A-Za-z]:[\\/]|[\\/])','once')), path=fullfile(pwd,path); end
    path=char(java.io.File(path).getCanonicalPath());
end
function key=pathKey(path)
    key=path; if ispc, key=lower(key); end
end
function tf=insideAny(path,roots)
    path=canonical(path); tf=false;
    for i=1:numel(roots)
        if strcmp(pathKey(path),pathKey(roots{i})) || startsWith(pathKey(path),[pathKey(roots{i}) filesep]), tf=true; return; end
    end
end
function value=friendlyLabel(item,key)
    token=regexp(key,'^g[0-9a-f]+-r(\d+)-(lf|opt|layout)$','tokens','once');
    if ~isempty(token)
        names=struct('lf','lead field','opt','optimized montage','layout','candidate layout');
        if strcmp(token{1},'0'), value=['Before growth: ' names.(token{2})];
        else, value=['Growth round ' token{1} ': ' names.(token{2})]; end
    elseif ~isempty(item.label) && ~strcmp(item.label,key), value=char(item.label);
    else, value=strrep(key,'-',' '); end
end
