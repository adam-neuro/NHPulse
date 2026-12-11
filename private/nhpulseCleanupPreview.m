function [accepted,app]=nhpulseCleanupPreview(plan,varargin)
% Nonmodal, resizable lifecycle preview; actions require an explicit checkbox.
    p=inputParser;
    addParameter(p,'visible','on',@(x) ischar(x)||isstring(x));
    addParameter(p,'wait',true,@(x) islogical(x)&&isscalar(x));
    parse(p,varargin{:}); options=p.Results;
    isCleanup=strcmp(plan.schema,'nhpulse.cleanupPlan');
    if isCleanup, title='Preview quarantine'; command='Quarantine selected';
    else
        title=['Preview ' plan.action]; command=[upper(plan.action(1)) plan.action(2:end)];
        if strcmp(plan.action,'purge'), command='Permanently delete'; end
    end
    fig=acsUiFigure('Name',title,'Position',[100 100 1120 720],'Visible',char(options.visible),'WindowStyle','normal');
    grid=uigridlayout(fig,[5 1]); grid.RowHeight={66,'1x',100,36,36};
    heading=uitextarea(grid,'Editable','off');
    tabs=uitabgroup(grid);
    tab=uitab(tabs,'Title','File decisions'); content=uigridlayout(tab,[1 1]);
    table=uitable(content,'ColumnName',{'Action','Path','Reason'}, ...
        'ColumnWidth',{125,440,'auto'},'ColumnEditable',[false false false]);
    if isCleanup
        rows=cell(numel(plan.files),3);
        for k=1:numel(plan.files), item=plan.files(k); rows(k,:)={item.action,item.source,item.reason}; end
        heading.Value={sprintf('%d artifact registration(s); %d downstream additions; %d file(s) to quarantine.', ...
            numel(plan.selected),numel(plan.addedDependents),nnz(strcmp({plan.files.action},'quarantine'))); ...
            ['Quarantine library: ' plan.quarantineRoot]; ...
            'Upstream inputs remain unless explicitly selected. Shared/external/uncertain bytes stay in place.'};
        selectedTab=uitab(tabs,'Title','Registrations'); g=uigridlayout(selectedTab,[1 1]);
        artifactTable=uitable(g,'ColumnName',{'Label','Status','Artifact ID','Manifest'},'ColumnEditable',false(1,4));
        values=cell(numel(plan.selected),4);
        for k=1:numel(plan.selected), a=plan.selected(k); values(k,:)={a.label,a.status,a.artifactId,a.manifestFile}; end
        artifactTable.Data=values;
        keptTab=uitab(tabs,'Title','Retained upstream'); g=uigridlayout(keptTab,[1 1]);
        keptTable=uitable(g,'ColumnName',{'Label','Status','Artifact ID','Manifest'},'ColumnEditable',false(1,4));
        values=cell(numel(plan.retainedUpstream),4);
        for k=1:numel(plan.retainedUpstream)
            a=plan.retainedUpstream(k); values(k,:)={a.label,a.status,a.artifactId,a.manifestFile};
        end
        keptTable.Data=values;
        warnings=plan.warnings;
    else
        rows=cell(numel(plan.rows),3);
        for k=1:numel(plan.rows), item=plan.rows(k); rows(k,:)={item.action,item.path,item.reason}; end
        heading.Value={['Quarantine entry: ' plan.folder];['State: ' plan.status]; ...
            'Restore refuses to overwrite newer work. Purge removes only verified quarantine contents, never active files.'};
        warnings={};
        if strcmp(plan.schema,'nhpulse.quarantineBatchPlan')
            entryTab=uitab(tabs,'Title','Selected quarantine entries'); g=uigridlayout(entryTab,[1 1]);
            entryTable=uitable(g,'ColumnName',{'Entry','Assessment'},'ColumnEditable',[false false]);
            values=cell(numel(plan.entries),2);
            for k=1:numel(plan.entries)
                assessment='Included in batch preflight';
                if ismember(plan.entries{k},plan.skipped), assessment='Already complete; skipped'; end
                values(k,:)={plan.entries{k},assessment};
            end
            entryTable.Data=values;
        end
    end
    table.Data=rows;
    messages=[plan.blockedReasons(:);warnings(:)];
    if isempty(messages), messages={'Preflight passed. Inspect the decisions before confirming.'}; end
    status=uitextarea(grid,'Editable','off','Value',messages);
    acknowledge=uicheckbox(grid,'Text','I reviewed these decisions and have paused other writes to these projects.', ...
        'Value',false,'ValueChangedFcn',@update);
    buttons=uigridlayout(grid,[1 3]); buttons.ColumnWidth={'1x',130,185}; buttons.Padding=[0 0 0 0];
    uilabel(buttons,'Text','Cancel makes no changes. Permanent deletion is a separate action.');
    uibutton(buttons,'Text','Cancel','ButtonPushedFcn',@(~,~) finish(false));
    accept=uibutton(buttons,'Text',command,'Enable','off','ButtonPushedFcn',@(~,~) finish(true));
    fig.CloseRequestFcn=@(~,~) finish(false);
    accepted=false; setappdata(fig,'accepted',false);
    app=struct('Figure',fig,'AcceptButton',accept,'Acknowledge',acknowledge,'FileTable',table,'Status',status);
    if options.wait
        uiwait(fig);
        if isgraphics(fig), accepted=getappdata(fig,'accepted'); delete(fig); end
    end
    function update(~,~)
        accept.Enable='off';
        if acknowledge.Value&&isempty(plan.blockedReasons), accept.Enable='on'; end
    end
    function finish(value)
        if value&&(~acknowledge.Value||~isempty(plan.blockedReasons)), return; end
        setappdata(fig,'accepted',value);
        if options.wait, fig.Visible='off'; uiresume(fig); else, delete(fig); end
    end
end
