function [accepted,app]=nhpulseProjectDuplicatePreview(plan,varargin)
% NHPULSEPROJECTDUPLICATEPREVIEW Review a complete project-copy plan; no writes.
    p=inputParser; addParameter(p,'visible','on',@(x) ischar(x)||isstring(x));
    addParameter(p,'wait',true,@(x) islogical(x)&&isscalar(x)); parse(p,varargin{:}); opts=p.Results;
    accepted=false; finished=false;
    fig=acsUiFigure('Name','Duplicate project','Position',[120 80 1080 720], ...
        'Visible','off','Tag','nhpulseProjectDuplicatePreview');
    grid=uigridlayout(fig,[6 1]); grid.RowHeight={88,34,'1x',64,100,38};
    uitextarea(grid,'Editable','off','Value',{['Source: ' plan.sourceRoot];['New project: ' plan.destination]; ...
        ['Display name: ' plan.displayName];sprintf('%d files | %.1f MiB | %d runs',numel(plan.files),plan.logicalBytes/1024^2,plan.runCount)});
    blocked=~isempty(plan.blockedReasons)||isempty(plan.files);
    issueCount=numel(plan.blockedReasons)+double(isempty(plan.files));
    if blocked
        statusText=sprintf('Cannot duplicate: %d blocking issue(s). Nothing has been copied.',issueCount);
        color=[0.7 0.12 0.08];
    else
        statusText='Ready to duplicate. Files are copied only after confirmation.'; color=[0.1 0.4 0.2];
    end
    status=uilabel(grid,'Text',statusText,'FontColor',color,'FontWeight','bold','WordWrap','on');
    tabs=uitabgroup(grid); tab=uitab(tabs,'Title','Files to copy'); container=uigridlayout(tab,[1 1]);
    table=uitable(container,'ColumnName',{'Source','New relative path','Bytes'}, ...
        'ColumnWidth',{'auto','auto',100},'ColumnEditable',false(1,3),'CellSelectionCallback',@onFile);
    cells=cell(numel(plan.files),3);
    for k=1:numel(plan.files), cells(k,:)={plan.files(k).source,plan.files(k).relativePath,plan.files(k).bytes}; end
    table.Data=cells;
    blockerTab=uitab(tabs,'Title',sprintf('Blocking issues (%d)',issueCount));
    container=uigridlayout(blockerTab,[1 1]);
    reasons=plan.blockedReasons(:); if isempty(plan.files), reasons{end+1}='No files were found in the selected project.'; end
    if isempty(reasons), reasons={'No blocking issues.'}; end
    blockers=uitextarea(container,'Editable','off','Value',reasons);
    if blocked, tabs.SelectedTab=blockerTab; end
    tab=uitab(tabs,'Title','Shared / directory references'); container=uigridlayout(tab,[1 1]);
    refs=uitable(container,'ColumnName',{'Reference','Policy'},'ColumnEditable',false(1,2)); cells=cell(0,2);
    for k=1:numel(plan.sharedReferences), cells(end+1,:)={plan.sharedReferences(k).path,'Shared software/raw DICOM reference; not copied'}; end %#ok<AGROW>
    for k=1:numel(plan.directoryReferences), cells(end+1,:)={plan.directoryReferences(k).path,'Relinked directory; only explicitly referenced files copied'}; end %#ok<AGROW>
    for k=1:numel(plan.missingReferences), cells(end+1,:)={plan.missingReferences(k).path,'Missing optional reference; relinked but not recovered'}; end %#ok<AGROW>
    for k=1:numel(plan.excludedFiles), cells(end+1,:)={plan.excludedFiles(k).source,plan.excludedFiles(k).reason}; end %#ok<AGROW>
    refs.Data=cells; details=uitextarea(grid,'Editable','off','Value',{''});
    warnings=uitextarea(grid,'Editable','off','Value',plan.warnings(:));
    buttons=uigridlayout(grid,[1 3]); buttons.Padding=[0 0 0 0]; buttons.ColumnWidth={'1x',100,180};
    uilabel(buttons,'Text','The original project stays in place.');
    cancel=uibutton(buttons,'Text','Cancel','ButtonPushedFcn',@(~,~) finish(false));
    accept=uibutton(buttons,'Text','Duplicate and open','ButtonPushedFcn',@(~,~) finish(true));
    if blocked
        accept.Enable='off'; accept.Tooltip='Resolve the listed blocking issues, then request a new preview. Selecting files does not enable this action.';
    end
    fig.CloseRequestFcn=@(~,~) finish(false);
    app=struct('Figure',fig,'AcceptButton',accept,'CancelButton',cancel,'FileTable',table,'ReferencesTable',refs, ...
        'StatusLabel',status,'BlockerArea',blockers,'Warnings',warnings,'Tabs',tabs,'BlockerTab',blockerTab);
    setappdata(fig,'nhpulseDuplicatePreviewReady',true); fig.Visible=char(opts.visible);
    if opts.wait
        if ~finished&&isgraphics(fig), uiwait(fig); end
        if isgraphics(fig), delete(fig); end; drawnow;
    end
    function onFile(~,event)
        if ~isempty(event.Indices)
            item=plan.files(event.Indices(1,1)); details.Value={item.source;item.relativePath};
        end
    end
    function finish(value)
        if finished, return; end
        if value&&(~isempty(plan.blockedReasons)||isempty(plan.files)), return; end
        accepted=value; finished=true;
        if opts.wait, uiresume(fig); fig.Visible='off'; else, delete(fig); end
    end
end
