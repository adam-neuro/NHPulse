function [accepted,app]=nhpulseProjectDuplicatePreview(plan,varargin)
% NHPULSEPROJECTDUPLICATEPREVIEW Review a complete project-copy plan; no writes.
    p=inputParser; addParameter(p,'visible','on',@(x) ischar(x)||isstring(x));
    addParameter(p,'wait',true,@(x) islogical(x)&&isscalar(x)); parse(p,varargin{:}); opts=p.Results;
    accepted=false;
    fig=acsUiFigure('Name','Duplicate project','Position',[120 80 1080 720],'Visible',char(opts.visible));
    grid=uigridlayout(fig,[5 1]); grid.RowHeight={88,'1x',64,120,38};
    uitextarea(grid,'Editable','off','Value',{['Source: ' plan.sourceRoot];['New project: ' plan.destination]; ...
        ['Display name: ' plan.displayName];sprintf('%d files | %.1f MiB | %d runs',numel(plan.files),plan.logicalBytes/1024^2,plan.runCount)});
    tabs=uitabgroup(grid); tab=uitab(tabs,'Title','Copied files'); container=uigridlayout(tab,[1 1]);
    table=uitable(container,'ColumnName',{'Source','New relative path','Bytes'}, ...
        'ColumnWidth',{'auto','auto',100},'ColumnEditable',false(1,3),'CellSelectionCallback',@onFile);
    cells=cell(numel(plan.files),3);
    for k=1:numel(plan.files), cells(k,:)={plan.files(k).source,plan.files(k).relativePath,plan.files(k).bytes}; end
    table.Data=cells;
    tab=uitab(tabs,'Title','Shared / directory references'); container=uigridlayout(tab,[1 1]);
    refs=uitable(container,'ColumnName',{'Reference','Policy'},'ColumnEditable',false(1,2)); cells=cell(0,2);
    for k=1:numel(plan.sharedReferences), cells(end+1,:)={plan.sharedReferences(k).path,'Shared software/raw DICOM reference; not copied'}; end %#ok<AGROW>
    for k=1:numel(plan.directoryReferences), cells(end+1,:)={plan.directoryReferences(k).path,'Relinked directory; only explicitly referenced files copied'}; end %#ok<AGROW>
    for k=1:numel(plan.missingReferences), cells(end+1,:)={plan.missingReferences(k).path,'Missing optional reference; relinked but not recovered'}; end %#ok<AGROW>
    for k=1:numel(plan.excludedFiles), cells(end+1,:)={plan.excludedFiles(k).source,plan.excludedFiles(k).reason}; end %#ok<AGROW>
    refs.Data=cells; details=uitextarea(grid,'Editable','off','Value',{''});
    uitextarea(grid,'Editable','off','Value',[plan.blockedReasons(:);plan.warnings(:)]);
    buttons=uigridlayout(grid,[1 3]); buttons.Padding=[0 0 0 0]; buttons.ColumnWidth={'1x',100,180};
    uilabel(buttons,'Text','The original project stays in place.');
    cancel=uibutton(buttons,'Text','Cancel','ButtonPushedFcn',@(~,~) finish(false));
    accept=uibutton(buttons,'Text','Duplicate and open','ButtonPushedFcn',@(~,~) finish(true));
    if ~isempty(plan.blockedReasons)||isempty(plan.files), accept.Enable='off'; end
    fig.CloseRequestFcn=@(~,~) finish(false);
    app=struct('Figure',fig,'AcceptButton',accept,'CancelButton',cancel,'FileTable',table,'ReferencesTable',refs);
    if opts.wait
        fig.WindowStyle='modal'; uiwait(fig); if isgraphics(fig), delete(fig); end; drawnow;
    end
    function onFile(~,event)
        if ~isempty(event.Indices)
            item=plan.files(event.Indices(1,1)); details.Value={item.source;item.relativePath};
        end
    end
    function finish(value)
        if value&&(~isempty(plan.blockedReasons)||isempty(plan.files)), return; end
        accepted=value;
        if opts.wait, uiresume(fig); fig.Visible='off'; else, delete(fig); end
    end
end
