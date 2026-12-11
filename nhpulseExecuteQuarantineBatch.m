function result=nhpulseExecuteQuarantineBatch(plan,varargin)
% NHPULSEEXECUTEQUARANTINEBATCH Execute a reviewed batch, stopping on failure.
% All entries are preflighted before the first mutation. Completed entries are
% not rolled back if a later operation fails; receipts record actual states.
    p=inputParser;
    addParameter(p,'confirm',false,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'confirmationText','',@(x) ischar(x)||isstring(x));
    addParameter(p,'progressFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    parse(p,varargin{:}); opts=p.Results;
    if ~opts.confirm|| ...
            (strcmp(plan.action,'purge')&&~strcmp(char(opts.confirmationText),'DELETE'))
        error('nhpulseExecuteQuarantineBatch:ConfirmationRequired','Confirm the batch preview; purge also requires confirmationText=''DELETE''.');
    end
    if ~strcmp(plan.schema,'nhpulse.quarantineBatchPlan')
        error('nhpulseExecuteQuarantineBatch:BadPlan','Pass a quarantine batch plan.');
    end
    fresh=nhpulsePlanQuarantineBatch(plan.entries,plan.action);
    if ~isempty(fresh.blockedReasons)
        error('nhpulseExecuteQuarantineBatch:Blocked','%s',strjoin(fresh.blockedReasons,newline));
    end
    if ~strcmp(jsonencode(plan),jsonencode(fresh))
        error('nhpulseExecuteQuarantineBatch:Changed','Selected entries or restore targets changed. Generate a new batch preview.');
    end
    outcomes=struct('folder',{},'status',{},'message',{});
    for k=1:numel(plan.entryPlans)
        item=plan.entryPlans{k};
        try
            progress(sprintf('%s entry %d/%d: %s',plan.action,k,numel(plan.entryPlans),item.folder));
            if strcmp(plan.action,'restore')
                out=nhpulseRestoreQuarantine(item.folder,'confirm',true,'progressFcn',@progress);
            else
                out=nhpulsePurgeQuarantine(item.folder,'confirm',true,'confirmationText','DELETE','progressFcn',@progress);
            end
            outcomes(end+1)=struct('folder',item.folder,'status',out.status,'message',''); %#ok<AGROW>
        catch err
            outcomes(end+1)=struct('folder',item.folder,'status','stopped','message',err.message); %#ok<AGROW>
            break;
        end
    end
    completed=nnz(ismember({outcomes.status},{'restored','purged'}));
    result=struct('action',plan.action,'completed',completed, ...
        'total',numel(plan.entryPlans),'passed',completed==numel(plan.entryPlans), ...
        'outcomes',outcomes,'skipped',{plan.skipped});
    function progress(message), if ~isempty(opts.progressFcn), opts.progressFcn(message); end; end
end
