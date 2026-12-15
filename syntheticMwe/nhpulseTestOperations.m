function report=nhpulseTestOperations()
% NHPULSETESTOPERATIONS Verify journals, cancellation, errors, and graph impact.
    root=tempname; mkdir(root);
    cleanup=onCleanup(@() rmdir(root,'s'));
    context=nhpulseCreateProjectContext(root,'operation-test');
    previous=getappdata(groot,'nhpulseOperationSink');
    operation=nhpulseOperation(context,'test',struct('mode','dummy'));
    guard=onCleanup(@() operation.Finish('interrupted'));
    acsReportOperationProgress('Meshing',0.25);
    operation.RequestCancel();
    try
        acsReportOperationProgress('Next checkpoint');
        error('test:MissingCancellation','Cancellation was ignored.');
    catch ME
        assert(strcmp(ME.identifier,'nhpulseOperation:Cancelled'));
        operation.Finish('cancelled',ME);
    end
    state=operation.GetState();
    assert(strcmp(state.status,'cancelled') && isfile(state.journalFile));
    assert(isequal(previous,getappdata(groot,'nhpulseOperationSink')));
    saved=nhpulseLastOperation(context);
    assert(strcmp(saved.status,'cancelled') && ~isempty(saved.error.report));
    assert(contains(saved.configurationJson,'dummy'));
    other=context; other.runId='another-run';
    assert(isempty(nhpulseLastOperation(other)));
    clear guard;
    % A click queued while an external solver blocks MATLAB must be handled
    % before the next phase is announced, even when reports are rapid.
    operation=nhpulseOperation(context,'queued solver cancel',struct());
    guard=onCleanup(@() operation.Finish('interrupted'));
    t=timer('ExecutionMode','singleShot','StartDelay',0.01, ...
        'TimerFcn',@(~,~) operation.RequestCancel());
    timerCleanup=onCleanup(@() stopTimer(t));
    start(t); java.lang.Thread.sleep(100);
    caught=false;
    try, acsReportOperationProgress('Starting unwanted next channel');
    catch err
        if ~strcmp(err.identifier,'nhpulseOperation:Cancelled'), rethrow(err); end
        caught=true; operation.Finish('cancelled',err);
    end
    assert(caught,'Queued cancellation was not processed at the next checkpoint.');
    state=operation.GetState();
    assert(~any(strcmp({state.events.message},'Starting unwanted next channel')), ...
        'The next phase was announced before pending cancellation was honored.');
    clear timerCleanup guard;
    file=fullfile(root,'fixture.mat'); value=1; save(file,'value');
    nhpulseRecordArtifact(root,context.runId,'anatomy','nhpulse.anatomy',file);
    layoutFile=fullfile(root,'layout.mat'); copyfile(file,layoutFile);
    capFile=fullfile(root,'cap.mat'); copyfile(file,capFile);
    nhpulseRecordArtifact(root,context.runId,'layout','nhpulse.layout',layoutFile,'parentKeys',{'anatomy'});
    nhpulseRecordArtifact(root,context.runId,'cap','nhpulse.manufacturingGeometry',capFile,'parentKeys',{'layout'});
    impact=nhpulseStageImpact(context,{'layout'});
    assert(numel(impact.outputIds)==1 && numel(impact.dependentIds)==1);
    impact=nhpulseStageImpact(context,{'anatomy'});
    assert(numel(impact.dependentIds)==2);
    report=struct('passed',true);
    disp('Operation journal, cancellation, and downstream impact tests passed.');
end
function stopTimer(t)
    if isvalid(t), stop(t); delete(t); end
end
