function app=nhpulseQuarantineManager(library,varargin)
% NHPULSEQUARANTINEMANAGER Preview restore/purge for managed quarantine entries.
    p=inputParser; addParameter(p,'visible','on',@(x) ischar(x)||isstring(x));
    parse(p,varargin{:});
    fig=acsUiFigure('Name','NHPulse Quarantine','Position',[100 100 1050 640],'Visible',char(p.Results.visible));
    grid=uigridlayout(fig,[5 1]); grid.RowHeight={36,'1x',90,36,56};
    toolbar=uigridlayout(grid,[1 3]); toolbar.ColumnWidth={'1x',90,90}; toolbar.Padding=[0 0 0 0];
    path=uieditfield(toolbar,'Value',char(library));
    uibutton(toolbar,'Text','Browse...','ButtonPushedFcn',@browse);
    uibutton(toolbar,'Text','Refresh','ButtonPushedFcn',@(~,~) refresh());
    table=uitable(grid,'ColumnName',{'State','Created','Reason','Original project(s)','Entry'}, ...
        'ColumnEditable',false(1,5),'CellSelectionCallback',@select);
    details=uitextarea(grid,'Editable','off','Value',{'Select a quarantined operation.'});
    buttons=uigridlayout(grid,[1 3]); buttons.ColumnWidth={'1x','1x','1x'};
    restore=uibutton(buttons,'Text','Preview restore...','Enable','off','ButtonPushedFcn',@(~,~) runAction('restore'));
    purge=uibutton(buttons,'Text','Preview permanent delete...','Enable','off','ButtonPushedFcn',@(~,~) runAction('purge'));
    uibutton(buttons,'Text','Close','ButtonPushedFcn',@closeManager);
    status=uitextarea(grid,'Editable','off','Value',{'No changes until an explicit preview confirmation.'});
    entries=[]; selected=[]; busy=false;
    fig.CloseRequestFcn=@closeManager;
    app=struct('Figure',fig,'Table',table,'Refresh',@refresh,'RestoreButton',restore,'PurgeButton',purge);
    refresh();
    function refresh()
        if busy, return; end
        entries=nhpulseListQuarantine(path.Value); selected=[];
        rows=cell(numel(entries),5);
        for k=1:numel(entries), e=entries(k); rows(k,:)={e.status,e.createdOn,e.reason,strjoin(e.sourceRoots,'; '),e.folder}; end
        table.Data=rows; restore.Enable='off'; purge.Enable='off';
    end
    function browse(~,~)
        if busy, return; end
        folder=uigetdir(path.Value,'Choose NHPulse quarantine library');
        if isequal(folder,0), return; end
        path.Value=folder; refresh();
    end
    function select(~,event)
        if busy||isempty(event.Indices), return; end
        selected=event.Indices(1,1); e=entries(selected);
        details.Value={e.folder;['Original project(s): ' strjoin(e.sourceRoots,'; ')];e.error};
        restore.Enable='on'; purge.Enable='on';
        if strcmp(e.status,'purged')||~isempty(e.error), restore.Enable='off'; purge.Enable='off'; end
    end
    function runAction(action)
        if busy||isempty(selected), return; end
        try
            entry=entries(selected).folder; plan=nhpulsePlanQuarantineAction(entry,action);
            accepted=nhpulseCleanupPreview(plan);
            if ~accepted, return; end
            if strcmp(action,'purge')
                answer=inputdlg({'Type DELETE to permanently delete these quarantine files.'}, ...
                    'Irreversible deletion',[1 70],{''});
                if isempty(answer)||~strcmp(answer{1},'DELETE'), return; end
            end
            busy=true; restore.Enable='off'; purge.Enable='off'; drawnow;
            cleanup=onCleanup(@() finish());
            if strcmp(action,'restore'), nhpulseRestoreQuarantine(entry,'confirm',true,'progressFcn',@progress);
            else, nhpulsePurgeQuarantine(entry,'confirm',true,'confirmationText','DELETE','progressFcn',@progress); end
            status.Value={['Completed: ' action];'Refresh the storage inspector and main app to see active project changes.'};
            clear cleanup; refresh();
        catch err
            finish(); uialert(fig,err.message,'Quarantine action stopped');
        end
    end
    function progress(message), status.Value={message}; drawnow; end
    function finish(), busy=false; end
    function closeManager(~,~)
        if busy
            uialert(fig,'Wait for the operation to complete before closing this window.','Operation in progress');
        else, delete(fig); end
    end
end
