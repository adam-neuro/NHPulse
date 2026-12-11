function result=nhpulsePurgeQuarantine(entry,varargin)
% NHPULSEPURGEQUARANTINE Permanently delete verified receipt-listed files only.
% Requires confirm=true AND confirmationText='DELETE'. Never deletes sources.
    p=inputParser;
    addParameter(p,'confirm',false,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'confirmationText','',@(x) ischar(x)||isstring(x));
    addParameter(p,'progressFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    parse(p,varargin{:}); options=p.Results;
    if ~options.confirm||~strcmp(char(options.confirmationText),'DELETE')
        error('nhpulsePurgeQuarantine:ConfirmationRequired','Permanent deletion requires confirm=true and confirmationText=''DELETE''.');
    end
    [receipt,folder]=nhpulseCleanupInternal('load',entry);
    lock=nhpulseCleanupInternal('lock',fileparts(folder)); %#ok<NASGU>
    plan=nhpulsePlanQuarantineAction(folder,'purge');
    if ~isempty(plan.blockedReasons), error('nhpulsePurgeQuarantine:Blocked','%s',strjoin(plan.blockedReasons,newline)); end
    receipt.status='purging'; saveReceipt();
    try
        for k=1:numel(receipt.managedFiles)
            item=receipt.managedFiles(k); path=nhpulseCleanupInternal('payload',folder,item.relativePath);
            if ~isfile(path), continue; end
            if ~isempty(options.progressFcn), options.progressFcn(['Permanently deleting quarantine file: ' path]); end
            % Recheck after callbacks: a progress callback is allowed to cancel,
            % not to substitute a new file between verification and deletion.
            nhpulseCleanupInternal('assertFile',item,path);
            delete(path);
        end
        receipt.status='purged'; receipt.purgedOn=char(datetime('now')); receipt.failure=''; saveReceipt();
    catch err
        receipt.failure=err.message; saveReceipt(); rethrow(err);
    end
    result=struct('folder',folder,'status','purged');
    function saveReceipt(), nhpulseCleanupInternal('save',folder,receipt); end
end
