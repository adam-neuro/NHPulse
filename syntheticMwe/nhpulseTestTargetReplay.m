function report=nhpulseTestTargetReplay()
% NHPULSETESTTARGETREPLAY Saved targets, editable lists, cancel, and inspection.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    volume=single(reshape(1:1000,10,10,10));
    anatomy=fullfile(root,'T1.nii'); segmentation=fullfile(root,'labels.nii');
    niftiwrite(volume,anatomy); niftiwrite(uint8(volume>0),segmentation);
    context=nhpulseCreateProjectContext(root,'target-test');
    nhpulseRecordArtifact(root,context.runId,'anatomy','nhpulse.anatomy',anatomy);
    nhpulseRecordArtifact(root,context.runId,'segmentation','nhpulse.segmentation', ...
        segmentation,'parentKeys',{'anatomy'});
    inputs=struct('anatomy','anatomy','segmentation','segmentation');
    quiet=struct('showFigures',false,'saveFigures',false,'verbose',false);
    supplied=quiet; supplied.targetVoxel=[2 3 4;6 7 8];
    initial=nhpulseServiceSelectTarget(context,inputs,supplied);
    targetFile=initial.artifacts.target.path;
    % Match the earlier walkthrough's nested viewer-source representation.
    targetSelection=initial.result;
    targetSelection.source=struct('source',struct('file',anatomy));
    save(targetFile,'targetSelection','-v7.3');
    nhpulseRecordArtifact(root,context.runId,'stimulation-target','nhpulse.target', ...
        targetFile,'parentKeys',{'anatomy','segmentation'});
    historical=nhpulseInspectStimulationTarget(targetFile);
    assert(isequal(historical.selectedVoxels,[2 3 4;6 7 8])); delete(historical.figure);
    callbackError=[];
    job=timer('StartDelay',0.5,'ExecutionMode','fixedSpacing','Period',0.3,'TimerFcn',@editTargets);
    timerCleanup=onCleanup(@() disposeTimer(job)); start(job);
    revised=nhpulseServiceSelectTarget(context,inputs,quiet);
    if ~isempty(callbackError), rethrow(callbackError); end
    assert(isequal(revised.result.targetVoxel,[6 7 8;9 8 7]));
    closeViewer(); clear timerCleanup;
    before=readBytes(targetFile);
    job=timer('StartDelay',0.5,'ExecutionMode','fixedSpacing','Period',0.3,'TimerFcn',@cancelTargets);
    timerCleanup=onCleanup(@() disposeTimer(job)); start(job);
    cancelled=false;
    try, nhpulseServiceSelectTarget(context,inputs,quiet);
    catch err
        if ~strcmp(err.identifier,'acsLabelVolumeOrientation:Canceled'), rethrow(err); end
        cancelled=true;
    end
    if ~isempty(callbackError), rethrow(callbackError); end
    assert(cancelled && isequal(before,readBytes(targetFile)));
    clear timerCleanup;
    inspected=nhpulseInspectStimulationTarget(targetFile);
    assert(isequal(inspected.selectedVoxels,[6 7 8;9 8 7]));
    fig=inspected.figure;
    assert(all(strcmp(get(findall(fig,'Style','pushbutton'),'Enable'),'off')));
    delete(fig); assert(isequal(before,readBytes(targetFile)));
    app=nhpulseApp(root,'visible','off','persistSession',false,'discoverLegacy','never');
    appCleanup=onCleanup(@() delete(app.Figure));
    items=app.WorkflowList.Items;
    index=find(startsWith(items,'Stimulation target'),1);
    app.WorkflowList.Value=items{index}; app.WorkflowList.ValueChangedFcn(app.WorkflowList,[]);
    assert(strcmp(app.ViewStageButton.Enable,'on'));
    report=struct('passed',true);
    fprintf('Target replay/edit/cancel/inspection self-test: PASS\n');

    function editTargets(~,~)
        ready=findall(groot,'Type','figure','Name','Raw volume orientation inspection');
        if ~isscalar(ready) || ~isappdata(ready,'acsSelectedVoxels'), return; end
        if ~strcmp(get(ready,'WaitStatus'),'waiting'), return; end
        stop(job);
        try
            fig=findViewer();
            assert(isequal(getappdata(fig,'acsSelectedVoxels'),[2 3 4;6 7 8]));
            assert(isequal(getappdata(fig,'acsCurrentVoxel'),[2 3 4]));
            list=findall(fig,'Tag','acsTargetList');
            list.Value=2; list.Callback(list,[]);
            assert(isequal(getappdata(fig,'acsCurrentVoxel'),[6 7 8]));
            list.Value=1; list.Callback(list,[]); press(fig,'Remove');
            sliders=findall(fig,'Style','slider');
            % Sliders are returned in reverse creation order (dim 3, 2, 1).
            desired=[9 8 7];
            for d=1:3
                control=sliders(4-d); control.Value=desired(d); control.Callback(control,[]);
            end
            press(fig,'Add voxel'); press(fig,'Accept targets');
        catch err
            callbackError=err; closeViewer();
        end
    end
    function cancelTargets(~,~)
        ready=findall(groot,'Type','figure','Name','Raw volume orientation inspection');
        if ~isscalar(ready) || ~isappdata(ready,'acsSelectedVoxels'), return; end
        if ~strcmp(get(ready,'WaitStatus'),'waiting'), return; end
        stop(job);
        try
            fig=findViewer(); press(fig,'Clear'); press(fig,'Cancel');
        catch err, callbackError=err; closeViewer(); end
    end
end
function fig=findViewer()
    fig=findall(groot,'Type','figure','Name','Raw volume orientation inspection');
    assert(isscalar(fig));
end
function press(fig,label)
    control=findall(fig,'Style','pushbutton','String',label);
    assert(isscalar(control)); control.Callback(control,[]);
end
function closeViewer()
    delete(findall(groot,'Type','figure','Name','Raw volume orientation inspection'));
end
function disposeTimer(job)
    if isvalid(job), stop(job); delete(job); end
end
function bytes=readBytes(file)
    fid=fopen(file,'rb'); cleanup=onCleanup(@() fclose(fid)); bytes=fread(fid,Inf,'*uint8');
end
