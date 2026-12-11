function app=nhpulseQuarantineManager(library,varargin)
% NHPULSEQUARANTINEMANAGER Preview restore/purge for managed quarantine entries.
    p=inputParser; addParameter(p,'visible','on',@(x) ischar(x)||isstring(x));
    parse(p,varargin{:});
    library=nhpulseStorageInternal('canonical',library);
    existing=findall(groot,'Type','figure','Tag','nhpulseQuarantineManager');
    for k=1:numel(existing)
        opened=getappdata(existing(k),'nhpulseQuarantineManager');
        if isstruct(opened)&&isfield(opened,'GetLibrary')&& ...
                nhpulseStorageInternal('same',opened.GetLibrary(),library)
            app=opened;
            if strcmp(p.Results.visible,'on'), app.Figure.Visible='on'; figure(app.Figure); end
            return;
        end
    end
    fig=acsUiFigure('Name','NHPulse Quarantine','Position',[100 100 1050 640], ...
        'Visible',char(p.Results.visible),'Tag','nhpulseQuarantineManager');
    grid=uigridlayout(fig,[5 1]); grid.RowHeight={36,'1x',90,44,56};
    toolbar=uigridlayout(grid,[1 3]); toolbar.ColumnWidth={'1x',90,90}; toolbar.Padding=[0 0 0 0];
    path=uieditfield(toolbar,'Value',char(library));
    uibutton(toolbar,'Text','Browse...','ButtonPushedFcn',@browse);
    uibutton(toolbar,'Text','Refresh','ButtonPushedFcn',@(~,~) refresh());
    table=uitable(grid,'ColumnName',{'State','Created','Reason','Original project(s)','Entry'}, ...
        'ColumnEditable',false(1,5),'CellSelectionCallback',@select);
    details=uitextarea(grid,'Editable','off','Value',{'Select a quarantined operation.'});
    buttons=uigridlayout(grid,[1 3]); buttons.ColumnWidth={'1x','1x','1x'};
    buttons.Padding=[0 0 0 0]; buttons.RowHeight={'1x'};
    restore=uibutton(buttons,'Text','Preview restore...','Enable','off','ButtonPushedFcn',@(~,~) runAction('restore'));
    purge=uibutton(buttons,'Text','Preview permanent delete...','Enable','off','ButtonPushedFcn',@(~,~) runAction('purge'));
    uibutton(buttons,'Text','Close','ButtonPushedFcn',@closeManager);
    status=uitextarea(grid,'Editable','off','Value',{'No changes until an explicit preview confirmation.'});
    entries=[]; selected=[]; busy=false;
    fig.CloseRequestFcn=@closeManager;
    app=struct('Figure',fig,'Table',table,'Refresh',@refresh,'RestoreButton',restore,'PurgeButton',purge);
    app.GetLibrary=@() nhpulseStorageInternal('canonical',path.Value);
    app.PlanAction=@planAction;
    setappdata(fig,'nhpulseQuarantineManager',app);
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
        if busy, return; end
        if isempty(event.Indices)
            selected=[]; restore.Enable='off'; purge.Enable='off';
            details.Value={'Select quarantine entries to preview an action.'}; return;
        end
        selected=unique(event.Indices(:,1));
        if numel(selected)==1
            e=entries(selected);
            details.Value={e.folder;['Original project(s): ' strjoin(e.sourceRoots,'; ')];e.error};
        else
            details.Value=[{sprintf('%d entries selected; the preview covers the entire selection.',numel(selected))}; ...
                reshape({entries(selected).folder},[],1)];
        end
        restore.Enable='on'; purge.Enable='on';
        if numel(selected)==1&&(strcmp(e.status,'purged')||~isempty(e.error)), restore.Enable='off'; purge.Enable='off'; end
    end
    function plan=planAction(action)
        if isempty(selected), error('nhpulseQuarantineManager:NoSelection','Select quarantine entries first.'); end
        if numel(selected)==1, plan=nhpulsePlanQuarantineAction(entries(selected).folder,action);
        else, plan=nhpulsePlanQuarantineBatch({entries(selected).folder},action); end
    end
    function runAction(action)
        if busy||isempty(selected), return; end
        try
            plan=planAction(action);
            accepted=nhpulseCleanupPreview(plan);
            if ~accepted, return; end
            if strcmp(action,'purge')
                answer=inputdlg({'Type DELETE to permanently delete these quarantine files.'}, ...
                    'Irreversible deletion',[1 70],{''});
                if isempty(answer)||~strcmp(answer{1},'DELETE'), return; end
            end
            busy=true; restore.Enable='off'; purge.Enable='off'; drawnow;
            cleanup=onCleanup(@() finish());
            if strcmp(plan.schema,'nhpulse.quarantineBatchPlan')
                result=nhpulseExecuteQuarantineBatch(plan,'confirm',true,'confirmationText','DELETE','progressFcn',@progress);
                if ~result.passed
                    clear cleanup; refresh();
                    uialert(fig,sprintf('%d/%d entries completed; remaining entries were not attempted. %s', ...
                        result.completed,result.total,result.outcomes(end).message),'Batch stopped'); return;
                end
            elseif strcmp(action,'restore'), nhpulseRestoreQuarantine(plan.folder,'confirm',true,'progressFcn',@progress);
            else, nhpulsePurgeQuarantine(plan.folder,'confirm',true,'confirmationText','DELETE','progressFcn',@progress); end
            message=['Completed: ' action];
            if strcmp(plan.schema,'nhpulse.quarantineBatchPlan')
                message=sprintf('Completed %s: %d entries; %d already complete.',action,result.completed,numel(result.skipped));
            end
            status.Value={message;'Refresh the storage inspector and main app to see active project changes.'};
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
