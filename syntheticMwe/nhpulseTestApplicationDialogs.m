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
    group=['NHPulseTest' strrep(char(java.util.UUID.randomUUID()),'-','')];
    prefCleanup=onCleanup(@() removeTestPreference(group));
    task='duplicate'; start(poller);
    assert(nhpulseConfirmProjectDuplication('preferenceGroup',group));
    if ~isempty(failure), rethrow(failure); end
    assert(~getpref(group,'confirmProjectDuplication',true));
    assert(nhpulseConfirmProjectDuplication('preferenceGroup',group));
    assert(isempty(findall(groot,'Tag','nhpulseLaunchConfirmation')),'Suppressed timing notice appeared again.');
    preview=struct('sourceRoot',tempdir,'destination',fullfile(tempdir,'unused-preview'), ...
        'displayName','Blocked preview test','files',struct('source','fixture.mat','relativePath','fixture.mat','bytes',1), ...
        'logicalBytes',1,'runCount',1,'sharedReferences',struct([]),'directoryReferences',struct([]), ...
        'missingReferences',struct([]),'excludedFiles',struct([]), ...
        'blockedReasons',{{'Unsupported object test: resolve this before duplicating.'}},'warnings',{{'No files have been copied.'}});
    task='preview'; start(poller);
    accepted=nhpulseProjectDuplicatePreview(preview);
    if ~isempty(failure), rethrow(failure); end
    assert(~accepted&&isempty(findall(groot,'Tag','nhpulseProjectDuplicatePreview')));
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
        elseif strcmp(task,'preview')
            windows=findall(groot,'Tag','nhpulseProjectDuplicatePreview');
            if isempty(windows)||~isappdata(windows(1),'nhpulseDuplicatePreviewReady'), return; end
            fig=windows(1); stop(timerObject);
            try
                assert(strcmp(fig.WindowStyle,'normal'),'Duplicate preview still monopolizes other windows.');
                button=findall(fig,'Type','uibutton','Text','Duplicate and open');
                assert(strcmp(button.Enable,'off'));
                groupTabs=findall(fig,'Type','uitabgroup');
                assert(contains(groupTabs.SelectedTab.Title,'Blocking issues'));
            catch ME, failure=ME; end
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
function removeTestPreference(group)
    if ispref(group), rmpref(group); end
end
