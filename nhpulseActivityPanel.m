function panel=nhpulseActivityPanel(parent,cancelCallback)
% NHPULSEACTIVITYPANEL Display real operation phases, timing, and diagnostics.
    grid=uigridlayout(parent,[5 1]);
    grid.RowHeight={36,56,24,'1x',26}; grid.Padding=[10 8 10 8];
    header=uigridlayout(grid,[1 3]); header.Padding=[0 0 0 0];
    header.ColumnWidth={'1x',120,130};
    status=uilabel(header,'Text','Idle','FontWeight','bold');
    elapsed=uilabel(header,'Text','Elapsed: 0 s');
    cancel=uibutton(header,'Text','Request cancel','Enable','off','ButtonPushedFcn',cancelCallback);
    phase=uitextarea(grid,'Editable','off','Value',{'No operation started.'});
    progress=uilabel(grid,'Text','Progress is reported by phase; no overall ETA.');
    log=uitextarea(grid,'Editable','off','FontName','Courier New','Value',{'No operation log.'});
    journal=uilabel(grid,'Text','Operation journals are local project records.');
    panel=struct('Update',@update,'Reset',@reset,'StatusLabel',status,'ElapsedLabel',elapsed, ...
        'PhaseArea',phase,'LogArea',log,'CancelButton',cancel,'JournalLabel',journal);
    function update(record)
        if ~isgraphics(grid), return; end
        status.Text=sprintf('%s: %s',upper(record.status),record.stage);
        elapsed.Text=sprintf('Elapsed: %.0f s',record.elapsedSeconds);
        phase.Value=splitlines(string(record.phase));
        if isfinite(record.fraction)
            progress.Text=sprintf('Current phase: %.0f%% (not an overall ETA)',100*record.fraction);
        elseif strcmp(record.status,'running')
            progress.Text='Working by phase; no overall percentage or ETA available.';
        else
            progress.Text='Operation ended; phase timings are listed below.';
        end
        lines=arrayfun(@(e) sprintf('[%7.1f s] %s',e.elapsedSeconds,e.message), ...
            record.events,'UniformOutput',false);
        if strcmp(record.status,'failed') && ~isempty(record.error.report)
            lines=[lines(:);cellstr(splitlines(string(record.error.report)))];
        end
        if isempty(lines), lines={'No phase messages yet.'}; end
        log.Value=lines;
        cancel.Enable='off';
        if strcmp(record.status,'running') && ~record.cancelRequested, cancel.Enable='on'; end
        if isempty(record.journalFile), journal.Text='No persistent journal is available for this operation.';
        else, journal.Text='Operation journal saved locally; hover for its path.'; end
        journal.Tooltip=record.journalFile;
    end
    function reset()
        status.Text='Idle'; elapsed.Text='Elapsed: 0 s'; cancel.Enable='off';
        phase.Value={'No operation recorded for this run.'};
        progress.Text='Progress is reported by phase; no overall ETA.';
        log.Value={'No operation log.'};
        journal.Text='Operation journals are local project records.'; journal.Tooltip='';
    end
end
