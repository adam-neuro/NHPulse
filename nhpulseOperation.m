function operation=nhpulseOperation(context, stage, configuration, callback)
% NHPULSEOPERATION Track a synchronous operation with cooperative cancellation.
% A private journal contains messages, settings JSON, timings, and error text.
% It never marks scientific artifacts current and does not kill external jobs.
    if nargin<4, callback=@(~) []; end
    started=tic; previous=getappdata(groot,'nhpulseOperationSink');
    [~,token]=fileparts(tempname);
    record=struct('schema','nhpulse.operation','schemaVersion',1,'runId',context.runId, ...
        'manifestFile',context.manifestFile,'stage',char(stage),'status','running', ...
        'startedOn',char(datetime('now')),'finishedOn','','elapsedSeconds',0, ...
        'phase','Preparing inputs','fraction',NaN,'cancelRequested',false, ...
        'configurationJson','','error',struct('identifier','','message','','report',''), ...
        'events',struct('elapsedSeconds',{},'message',{},'fraction',{}));
    try, record.configurationJson=jsonencode(configuration);
    catch, record.configurationJson='Configuration is not JSON serializable; consult saved stage settings.'; end
    file=''; lastWrite=-Inf;
    try
        if ~isempty(context.projectRoot)
            folder=fullfile(context.projectRoot,'.nhpulse','operations',context.runId);
            if ~isfolder(folder), mkdir(folder); end
            file=fullfile(folder,[char(datetime('now','Format','yyyyMMdd_HHmmss')) '_' token(end-7:end) '.mat']);
        end
    catch ME
        warning('nhpulseOperation:JournalUnavailable','Operation journal unavailable: %s',ME.message);
    end
    setappdata(groot,'nhpulseOperationSink',struct('token',token,'report',@report));
    operation=struct('Report',@report,'RequestCancel',@requestCancel, ...
        'Finish',@finish,'GetState',@snapshot,'journalFile',file);
    append('Starting operation; cancellation is checked between phases.',NaN);
    persist(true); publish();

    function report(message,fraction)
        if nargin<2, fraction=NaN; end
        if ~strcmp(record.status,'running'), return; end
        % Flush pending UI callbacks before announcing or starting the next
        % phase. This safe boundary uses unthrottled event processing.
        drawnow;
        checkCancellation();
        append(message,fraction); persist(false); publish();
        drawnow;
        checkCancellation();
    end

    function checkCancellation()
        if record.cancelRequested
            error('nhpulseOperation:Cancelled', ...
                'Cancellation requested. Stopped at a safe phase boundary; existing files were not rolled back.');
        end
    end

    function requestCancel()
        if ~strcmp(record.status,'running'), return; end
        record.cancelRequested=true;
        append('Cancellation requested; waiting for the next safe checkpoint. External solvers are not terminated.',NaN);
        persist(true); publish();
    end

    function finish(status,exception)
        if nargin<2, exception=[]; end
        if ~strcmp(record.status,'running'), return; end
        record.status=char(status); record.finishedOn=char(datetime('now'));
        if ~isempty(exception)
            record.error=struct('identifier',exception.identifier,'message',exception.message, ...
                'report',getReport(exception,'extended','hyperlinks','off'));
        end
        append(['Operation ' record.status '.'],NaN);
        current=getappdata(groot,'nhpulseOperationSink');
        if isstruct(current) && isfield(current,'token') && strcmp(current.token,token)
            if isempty(previous), rmappdata(groot,'nhpulseOperationSink');
            else, setappdata(groot,'nhpulseOperationSink',previous); end
        end
        persist(true); publish();
    end

    function append(message,fraction)
        record.elapsedSeconds=toc(started); record.phase=char(message);
        record.fraction=fraction;
        record.events(end+1)=struct('elapsedSeconds',record.elapsedSeconds, ...
            'message',char(message),'fraction',fraction);
        if numel(record.events)>400, record.events=record.events(end-399:end); end
    end

    function state=snapshot()
        state=record;
        if strcmp(record.status,'running'), state.elapsedSeconds=toc(started); end
        state.journalFile=file;
    end

    function publish()
        callback(snapshot());
    end

    function persist(force)
        if isempty(file) || (~force && toc(started)-lastWrite<0.5), return; end
        temporary=[tempname(fileparts(file)) '.mat'];
        try
            save(temporary,'record','-v7');
            [ok,message]=movefile(temporary,file,'f');
            if ~ok, error('nhpulseOperation:WriteFailed','%s',message); end
            lastWrite=toc(started);
        catch ME
            if isfile(temporary), delete(temporary); end
            warning('nhpulseOperation:JournalUnavailable','Could not update operation journal: %s',ME.message);
            file='';
        end
    end
end
