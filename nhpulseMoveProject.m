function result=nhpulseMoveProject(plan,varargin)
% NHPULSEMOVEPROJECT Verified copy first; source quarantine, never source purge.
% If source quarantine fails after a verified copy, both locations are retained.
    p=inputParser;
    addParameter(p,'confirm',false,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'progressFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    parse(p,varargin{:}); options=p.Results;
    if ~options.confirm, error('nhpulseMoveProject:ConfirmationRequired','Review both copy and source-cleanup decisions, then pass confirm=true.'); end
    if ~strcmp(plan.schema,'nhpulse.projectMovePlan')||~isempty(plan.blockedReasons)
        error('nhpulseMoveProject:Blocked','Move plan is invalid/blocked; regenerate its preview.');
    end
    copied=nhpulseDuplicateProject(plan.duplicate,'progressFcn',@copyProgress);
    result=struct('projectRoot',copied.projectRoot,'verified',copied.verified, ...
        'sourceQuarantined',false,'quarantine',[],'warning','');
    try
        roots=unique([plan.cleanup.auditRoots {copied.projectRoot}],'stable');
        audit=nhpulseAuditStorage(roots,'verifyContent',true,'verbose',false,'progressFcn',@emit);
        cleanup=nhpulsePlanCleanup(audit,'scope','projects', ...
            'projectRoots',plan.cleanup.projectRoots,'quarantineRoot',plan.cleanup.quarantineRoot, ...
            'reason',plan.cleanup.reason,'progressFcn',@emit);
        if ~isempty(cleanup.blockedReasons)|| ...
                ~strcmp(jsonencode(cleanup.files),jsonencode(plan.cleanup.files))
            error('nhpulseMoveProject:SourceChanged','The source cleanup decisions changed after duplication. Inspect a fresh cleanup preview.');
        end
        result.quarantine=nhpulseQuarantine(cleanup,'confirm',true,'progressFcn',@emit);
        result.sourceQuarantined=true;
    catch err
        result.warning=sprintf('Verified copy is available at %s. Source cleanup did not complete; inspect/restore any incomplete quarantine entry before retrying. %s',copied.projectRoot,err.message);
        warning('nhpulseMoveProject:CopyRetained','%s',result.warning);
    end
    function copyProgress(event), emit(event.message); end
    function emit(message), if ~isempty(options.progressFcn), options.progressFcn(message); end; end
end
