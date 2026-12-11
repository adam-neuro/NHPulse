function entries=nhpulseListQuarantine(library)
% NHPULSELISTQUARANTINE List direct managed entries without recursive discovery.
    library=nhpulseStorageInternal('canonical',library);
    if ~isfile(fullfile(library,'nhpulse-quarantine.json'))
        error('nhpulseListQuarantine:NotLibrary','Choose a directory containing nhpulse-quarantine.json.');
    end
    listing=dir(library); listing=listing([listing.isdir]);
    entries=struct('folder',{},'status',{},'createdOn',{},'reason',{},'sourceRoots',{},'error',{});
    for k=1:numel(listing)
        folder=fullfile(library,listing(k).name);
        if ~isfile(fullfile(folder,'nhpulse-quarantine-entry.json')), continue; end
        entry=struct('folder',folder,'status','unreadable','createdOn','','reason','', ...
            'sourceRoots',{{}},'error','');
        try
            record=nhpulseCleanupInternal('load',folder);
            entry.status=record.status; entry.createdOn=record.createdOn; entry.reason=record.reason;
            entry.sourceRoots=cellstr(record.sourceRoots);
        catch err, entry.error=err.message; end
        entries(end+1)=entry; %#ok<AGROW>
    end
end
