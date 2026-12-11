function plan=nhpulsePlanQuarantineBatch(entries,action)
% NHPULSEPLANQUARANTINEBATCH Preview all selected restore/purge entries together.
% Exact consecutive manifest histories are planned newest-first without writes.
    action=validatestring(action,{'restore','purge'});
    entries=cellstr(entries);
    entries=cellfun(@(p) nhpulseStorageInternal('canonical',p),entries,'UniformOutput',false);
    entries=unique(entries,'stable');
    plans={}; blocked={}; skipped={}; processed={}; receipts={};
    rows=struct('path',{},'action',{},'reason',{});
    if isempty(entries), blocked={'Select at least one quarantine entry.'}; end
    for k=1:numel(entries)
        [receipt,folder]=nhpulseCleanupInternal('load',entries{k});
        entries{k}=folder;
        if any(strcmp(processed,folder)), continue; end
        processed{end+1}=folder; %#ok<AGROW>
        if (strcmp(action,'purge')&&strcmp(receipt.status,'purged'))|| ...
                (strcmp(action,'restore')&&strcmp(receipt.status,'restored'))
            skipped{end+1}=folder; %#ok<AGROW>
            continue;
        end
        item=nhpulsePlanQuarantineAction(folder,action); plans{end+1}=item; receipts{end+1}=receipt; %#ok<AGROW>
    end
    if strcmp(action,'restore')
        for a=1:numel(plans)
            for b=a+1:numel(plans)
                first=plans{a}; second=plans{b}; overlap=false;
                for r=1:numel(first.rows)
                    for s=1:numel(second.rows)
                        x=first.rows(r); y=second.rows(s);
                        sameManifest=strcmp(x.action,'restore registrations')&&strcmp(y.action,'restore registrations');
                        overlap=overlap||(~sameManifest&&nhpulseStorageInternal('same',x.path,y.path))|| ...
                            (strcmp(x.action,'restore folder')&&nhpulseStorageInternal('inside',y.path,x.path))|| ...
                            (strcmp(y.action,'restore folder')&&nhpulseStorageInternal('inside',x.path,y.path));
                    end
                end
                if overlap
                    blocked{end+1}=sprintf('Restore entries contain conflicting file/folder destinations: %s and %s. Choose which version to restore.',first.folder,second.folder); %#ok<AGROW>
                end
            end
        end
        % Simulate only manifest hashes, never write a speculative manifest.
        % A later cleanup's before-image can make an earlier cleanup ready.
        pending=1:numel(plans); ordered={}; virtual=struct('path',{},'sha256',{});
        while ~isempty(pending)
            ready=[]; attempts=cell(size(pending));
            for k=1:numel(pending)
                index=pending(k);
                attempts{k}=nhpulsePlanQuarantineAction(plans{index}.folder,'restore','manifestHashes',virtual);
                if isempty(attempts{k}.blockedReasons), ready=k; break; end
            end
            if isempty(ready)
                for k=1:numel(attempts)
                    for b=1:numel(attempts{k}.blockedReasons)
                        blocked{end+1}=[attempts{k}.folder ': ' attempts{k}.blockedReasons{b}]; %#ok<AGROW>
                    end
                end
                break;
            end
            index=pending(ready); ordered{end+1}=attempts{ready}; %#ok<AGROW>
            metadata=receipts{index}.metadata;
            for m=1:numel(metadata)
                slot=find(strcmp({virtual.path},metadata(m).source),1);
                if isempty(slot), slot=numel(virtual)+1; end
                virtual(slot)=struct('path',metadata(m).source,'sha256',metadata(m).beforeHash);
            end
            pending(ready)=[];
        end
        if isempty(pending), plans=ordered; end
    end
    for k=1:numel(plans)
        item=plans{k}; [~,id]=fileparts(item.folder);
        if ~strcmp(action,'restore')
            for b=1:numel(item.blockedReasons), blocked{end+1}=[item.folder ': ' item.blockedReasons{b}]; end %#ok<AGROW>
        end
        for r=1:numel(item.rows)
            row=item.rows(r); row.reason=[id ': ' row.reason]; rows(end+1)=row; %#ok<AGROW>
        end
    end
    if isempty(plans)&&~isempty(entries), blocked{end+1}='All selected entries have already completed this action.'; end
    entries=unique(entries,'stable');
    plan=struct('schema','nhpulse.quarantineBatchPlan','schemaVersion',1,'action',action, ...
        'folder',sprintf('%d selected quarantine entries',numel(entries)), ...
        'status',sprintf('%d actionable, %d already complete',numel(plans),numel(skipped)), ...
        'entries',{entries},'entryPlans',{plans},'skipped',{skipped}, ...
        'rows',rows,'blockedReasons',{unique(blocked,'stable')});
end
