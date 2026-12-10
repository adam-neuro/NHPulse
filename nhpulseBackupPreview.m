function [plan,app]=nhpulseBackupPreview(audit,scope,indices,destination,varargin)
% NHPULSEBACKUPPREVIEW Review inclusion/exclusions before any copy is made.
% plan=[] on Cancel. The preview never writes project or backup files.
    p=inputParser;
    addParameter(p,'visible','on',@(x) ischar(x)||isstring(x));
    addParameter(p,'wait',true,@(x) islogical(x)&&isscalar(x));
    parse(p,varargin{:}); opts=p.Results;
    plan=[]; current=[];
    fig=acsUiFigure('Name','Verify archive/backup selection','Position',[120 100 1040 700], ...
        'Visible',char(opts.visible));
    grid=uigridlayout(fig,[6 1]); grid.RowHeight={76,32,'1x',64,104,38};
    summary=uitextarea(grid,'Editable','off');
    external=uicheckbox(grid,'Text','Include explicitly referenced external files (may be large or cloud-managed)', ...
        'Value',false,'ValueChangedFcn',@(~,~) update());
    tabs=uitabgroup(grid); tab=uitab(tabs,'Title','Included files'); inside=uigridlayout(tab,[1 1]);
    included=uitable(inside,'ColumnName',{'Source','Stored path','Bytes','Relationship'}, ...
        'ColumnWidth',{'auto','auto',100,140},'ColumnEditable',false(1,4),'CellSelectionCallback',@onFile);
    tab=uitab(tabs,'Title','Omitted references'); inside=uigridlayout(tab,[1 1]);
    omitted=uitable(inside,'ColumnName',{'Source','Reason'},'ColumnEditable',false(1,2),'CellSelectionCallback',@onOmitted);
    fileDetails=uitextarea(grid,'Editable','off','Value',{''});
    warnings=uitextarea(grid,'Editable','off');
    buttons=uigridlayout(grid,[1 3]); buttons.ColumnWidth={'1x',110,210}; buttons.Padding=[0 0 0 0];
    uilabel(buttons,'Text','Original files are never removed.');
    cancel=uibutton(buttons,'Text','Cancel','ButtonPushedFcn',@(~,~) finish(false));
    accept=uibutton(buttons,'Text','Create verified backup','ButtonPushedFcn',@(~,~) finish(true));
    fig.CloseRequestFcn=@(~,~) finish(false);
    app=struct('Figure',fig,'IncludedTable',included,'OmittedTable',omitted, ...
        'Warnings',warnings,'Summary',summary,'ExternalCheckBox',external, ...
        'AcceptButton',accept,'CancelButton',cancel,'GetPlan',@getPlan,'FileDetails',fileDetails);
    update();
    if opts.wait
        fig.WindowStyle='modal'; uiwait(fig);
        if isgraphics(fig), delete(fig); end
        drawnow;
    end
    function value=getPlan(), value=current; end
    function onFile(~,event)
        if isempty(event.Indices), return; end
        item=current.files(event.Indices(1,1));
        fileDetails.Value={['Source: ' item.source];['Stored path: ' item.relativePath]};
    end
    function onOmitted(~,event)
        if isempty(event.Indices), return; end
        item=current.excluded(event.Indices(1,1)); fileDetails.Value={item.source;item.reason};
    end
    function update()
        current=nhpulsePlanBackup(audit,destination,'scope',scope,'indices',indices,'includeExternal',external.Value);
        summary.Value={current.scopeLabel;strjoin({current.targets.label},'; ');current.destination; ...
            sprintf('%d included files | %.1f MiB | %d omitted references',numel(current.files),current.logicalBytes/1024^2,numel(current.excluded))};
        cells=cell(numel(current.files),4);
        for k=1:numel(current.files)
            item=current.files(k); cells(k,:)={item.source,item.relativePath,item.bytes,item.relationship};
        end
        included.Data=cells; fileDetails.Value={''}; cells=cell(numel(current.excluded),2);
        for k=1:numel(current.excluded), cells(k,:)={current.excluded(k).source,current.excluded(k).reason}; end
        omitted.Data=cells; warnings.Value=[current.blockedReasons(:);current.warnings(:)];
        accept.Enable='on';
        if ~isempty(current.blockedReasons)||isempty(current.files), accept.Enable='off'; end
    end
    function finish(accepted)
        if accepted
            if isempty(current.files)||~isempty(current.blockedReasons), return; end
            plan=current;
        else, plan=[]; end
        if opts.wait, uiresume(fig); fig.Visible='off';
        elseif accepted, fig.Visible='off';
        else, delete(fig); end
    end
end
