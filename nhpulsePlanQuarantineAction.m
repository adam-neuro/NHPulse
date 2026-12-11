function plan=nhpulsePlanQuarantineAction(entry,action,varargin)
% NHPULSEPLANQUARANTINEACTION Read-only restore/purge preflight and conflicts.
    action=validatestring(action,{'restore','purge'});
    p=inputParser;
    addParameter(p,'manifestHashes',struct('path',{},'sha256',{}),@isstruct);
    parse(p,varargin{:}); virtual=p.Results.manifestHashes;
    [receipt,folder]=nhpulseCleanupInternal('load',entry);
    blocked={}; rows=struct('path',{},'action',{},'reason',{});
    if strcmp(action,'restore')
        if ~ismember(receipt.status,{'quarantined','incomplete','quarantining','preparing','restoring'})
            blocked{end+1}=['Entry cannot be restored from state ' receipt.status '.'];
        end
        for k=1:numel(receipt.directories)
            item=receipt.directories(k); target=payload(item.relativePath);
            if isfolder(target)
                if isfolder(item.source)||isfile(item.source), blocked{end+1}=['Restore destination already exists: ' item.source]; end %#ok<AGROW>
                rows(end+1)=row(item.source,'restore folder','Restore entire original project without merging/overwriting.'); %#ok<AGROW>
            elseif ~isfolder(item.source)
                blocked{end+1}=['Both project source and quarantine payload are missing: ' item.source]; %#ok<AGROW>
            end
        end
        for k=1:numel(receipt.files)
            item=receipt.files(k); target=payload(item.relativePath);
            if isfile(target)
                verify(item,target);
                if any(arrayfun(@(d) inside(item.source,d.source),receipt.directories)), continue; end
                if isfile(item.source)||isfolder(item.source), blocked{end+1}=['Refusing to overwrite newer/original data: ' item.source]; end %#ok<AGROW>
                rows(end+1)=row(item.source,'restore file','Return verified bytes to their original path.'); %#ok<AGROW>
            elseif isfile(item.source)
                verify(item,item.source);
            else, blocked{end+1}=['File missing from both locations: ' item.source]; end %#ok<AGROW>
        end
        for k=1:numel(receipt.metadata)
            item=receipt.metadata(k); before=payload(item.beforePath); verify(struct('sha256',item.beforeHash),before);
            if ~isfile(item.source)
                blocked{end+1}=['Active manifest is missing; restore refuses to guess: ' item.source]; %#ok<AGROW>
            else
                match=[];
                if ~isempty(virtual), match=find(strcmp({virtual.path},item.source),1); end
                if isempty(match), hash=nhpulseStorageInternal('hash',item.source);
                else, hash=virtual(match).sha256; end
                if ~ismember(hash,{item.beforeHash,item.afterHash})
                    blocked{end+1}=['Active registrations changed since cleanup; restore would overwrite newer work: ' item.source]; %#ok<AGROW>
                end
            end
            rows(end+1)=row(item.source,'restore registrations','Restore exact original manifest only if no subsequent edits conflict.'); %#ok<AGROW>
        end
    else
        if ~ismember(receipt.status,{'quarantined','restored','purging'})
            blocked{end+1}=['Restore/recover an incomplete operation before purging (state: ' receipt.status ').'];
        end
        for k=1:numel(receipt.managedFiles)
            item=receipt.managedFiles(k); path=payload(item.relativePath);
            if isfile(path)
                verify(item,path); rows(end+1)=row(path,'permanent delete','Receipt-listed verified quarantine bytes only.'); %#ok<AGROW>
            elseif ~ismember(receipt.status,{'restored','purging'})
                blocked{end+1}=['Quarantine payload is missing: ' path]; %#ok<AGROW>
            end
        end
    end
    actual=nhpulseCleanupInternal('inventory',folder);
    allowed={fullfile(folder,'nhpulse-quarantine-entry.json')};
    for k=1:numel(receipt.managedFiles), allowed{end+1}=payload(receipt.managedFiles(k).relativePath); end %#ok<AGROW>
    unknown=actual(~cellfun(@(path) any(cellfun(@(a) same(a,path),allowed)),actual));
    if ~isempty(unknown)
        blocked{end+1}=['Unlisted files in quarantine; inspect them manually before proceeding: ' strjoin(unknown,', ')];
    end
    plan=struct('schema','nhpulse.quarantineActionPlan','schemaVersion',1,'action',action, ...
        'folder',folder,'status',receipt.status,'rows',rows,'blockedReasons',{unique(blocked,'stable')}, ...
        'receiptHash',nhpulseStorageInternal('hash',fullfile(folder,'nhpulse-quarantine-entry.json')));
    function path=payload(relative), path=nhpulseCleanupInternal('payload',folder,relative); end
    function verify(item,path)
        if ~isfile(path)||~strcmp(nhpulseStorageInternal('hash',path),item.sha256)
            blocked{end+1}=['Checksum verification failed: ' path];
        end
    end
end
function value=row(path,action,reason), value=struct('path',path,'action',action,'reason',reason); end
function value=inside(path,root), value=nhpulseStorageInternal('inside',path,root); end
function value=same(a,b), value=nhpulseStorageInternal('same',a,b); end
