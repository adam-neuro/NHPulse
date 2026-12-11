function result=nhpulseRestoreQuarantine(entry,varargin)
% NHPULSERESTOREQUARANTINE Restore bytes and registrations without overwrites.
    p=inputParser;
    addParameter(p,'confirm',false,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'progressFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    parse(p,varargin{:}); options=p.Results;
    if ~options.confirm, error('nhpulseRestoreQuarantine:ConfirmationRequired','Review nhpulsePlanQuarantineAction first; pass confirm=true to restore.'); end
    [receipt,folder]=nhpulseCleanupInternal('load',entry);
    lock=nhpulseCleanupInternal('lock',fileparts(folder)); %#ok<NASGU>
    plan=nhpulsePlanQuarantineAction(folder,'restore');
    if ~isempty(plan.blockedReasons), error('nhpulseRestoreQuarantine:Blocked','%s',strjoin(plan.blockedReasons,newline)); end
    receipt.status='restoring'; saveReceipt();
    try
        for k=1:numel(receipt.directories)
            item=receipt.directories(k); from=payload(item.relativePath);
            if isfolder(from)
                emit(['Restoring project: ' item.source]);
                nhpulseCleanupInternal('moveLocal',from,item.source);
            end
        end
        for k=1:numel(receipt.files)
            item=receipt.files(k); from=payload(item.relativePath);
            if isfile(from)
                emit(['Restoring file: ' item.source]);
                if ~isfolder(fileparts(item.source)), mkdir(fileparts(item.source)); end
                nhpulseCleanupInternal('assertFile',item,from);
                nhpulseCleanupInternal('moveLocal',from,item.source);
            end
            nhpulseCleanupInternal('assertFile',item,item.source);
        end
        for k=1:numel(receipt.metadata)
            item=receipt.metadata(k); hash=nhpulseStorageInternal('hash',item.source);
            if strcmp(hash,item.beforeHash), continue; end
            if ~strcmp(hash,item.afterHash), error('nhpulseRestoreQuarantine:Changed','Manifest changed during restore: %s',item.source); end
            emit(['Restoring registrations: ' item.source]);
            if ~strcmp(nhpulseStorageInternal('hash',item.source),item.afterHash)
                error('nhpulseRestoreQuarantine:Changed','Manifest changed during restore: %s',item.source);
            end
            nhpulseCleanupInternal('replace',payload(item.beforePath),item.source);
        end
        receipt.status='restored'; receipt.restoredOn=char(datetime('now')); receipt.failure=''; saveReceipt();
    catch err
        receipt.failure=err.message; saveReceipt(); rethrow(err);
    end
    result=struct('folder',folder,'status','restored','sourceRoots',{receipt.sourceRoots});
    function path=payload(relative), path=nhpulseCleanupInternal('payload',folder,relative); end
    function saveReceipt(), nhpulseCleanupInternal('save',folder,receipt); end
    function emit(message), if ~isempty(options.progressFcn), options.progressFcn(message); end; end
end
