function report = nhpulseTestApplicationDialogs()
% NHPULSETESTAPPLICATIONDIALOGS Check compact settings and prompt suppression.
    failure=[];
    attempts=0;
    task='settings';
    poller=timer('ExecutionMode','fixedSpacing','Period',0.5,'StartDelay',0.5, ...
        'TimerFcn',@interact);
    cleanup=onCleanup(@() delete(poller));
    start(poller);
    [~,selection]=nhpulseEditStageSettings('modeling');
    assert(~selection.accepted);
    if ~isempty(failure), rethrow(failure); end
    task='confirm'; start(poller);
    [proceed,suppress]=nhpulseConfirmStageLaunch('Test launch','Routine information.');
    if ~isempty(failure), rethrow(failure); end
    assert(proceed && suppress);
    assert(isempty(findall(groot,'Tag','nhpulseLaunchConfirmation')), ...
        'Confirmation survived into subsequent stage execution.');
    task='cancel'; start(poller);
    [proceed,suppress]=nhpulseConfirmStageLaunch('Cancel launch','Routine information.');
    if ~isempty(failure), rethrow(failure); end
    assert(~proceed && ~suppress);
    assert(isempty(findall(groot,'Tag','nhpulseLaunchConfirmation')));
    report=struct('passed',true);
    fprintf('Application dialog sizing and suppression checks passed.\n');

    function interact(timerObject,~)
        if strcmp(task,'settings')
            fig=findall(groot,'Tag','nhpulseStageSettings');
            if isempty(fig) || ~isappdata(fig(1),'nhpulseSettingsReady'), return; end
            fig=fig(1);
            try
                attempts=attempts+1;
                if attempts==1, fig.Position=[100 100 600 400]; end
                drawnow;
                area=findall(fig,'Tag','nhpulseAdvancedOptions');
                scroll(area.Parent.Parent.Parent,'bottom'); drawnow;
                if area.Position(4)<80 && attempts<20, return; end
                assert(area.Position(4)>=80,mat2str(area.Position));
                apply=findall(fig,'Type','uibutton','Text','Apply');
                assert(apply.Position(4)>=28);
                assert(apply.Parent.Position(2)>=0);
            catch ME
                failure=ME;
            end
            stop(timerObject);
            fig.CloseRequestFcn(fig,[]);
        else
            fig=findall(groot,'Tag','nhpulseLaunchConfirmation');
            if isempty(fig) || ~strcmp(fig(1).Visible,'on'), return; end
            fig=fig(1); stop(timerObject);
            if strcmp(task,'cancel')
                fig.CloseRequestFcn(fig,[]);
            else
                box=findall(fig,'Tag','nhpulseSuppressLaunchConfirmation');
                box.Value=true;
                button=findall(fig,'Type','uibutton','Text','Continue');
                button.ButtonPushedFcn(button,[]);
            end
            if isgraphics(fig)
                failure=MException('nhpulseTestApplicationDialogs:DialogStillOpen', ...
                    'The launch dialog was not deleted immediately by its callback.');
            end
        end
    end
end
