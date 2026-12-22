function app = nhpulseApp(varargin)
% NHPULSEAPP Open the manifest-backed NHPulse application shell.
%
% app = nhpulseApp() opens the current folder. nhpulseApp(projectRoot)
% opens a specific output/project root. The shell does not replace existing
% specialized tools; it selects a run, reports artifact state, and launches
% those tools with explicit manifest-backed inputs.
%
% Name-value options:
%   projectRoot   : project/output root [configured outputRoot, otherwise pwd]
%   verifyContent : recompute artifact fingerprints while refreshing [false]
%   discoverLegacy: 'auto', 'always', or 'never' ['auto']
%   visible       : 'on' or 'off' ['on']
%   persistSession: restore/save project-local settings and navigation [true]

% The returned struct exposes UI handles for testing and automation. Runtime
% state is stored on app.Figure.UserData rather than in the base workspace.

    ensureApplicationPath();
    [projectRoot, opts] = parseInputs(varargin{:});
    workflow = workflowDefinitions();
    activeOperation=[]; operationTimer=[];

    fig = acsUiFigure('Name', 'NHPulse Project', 'Color', [0.97 0.97 0.97], ...
        'Position', centeredPosition([1240 760]), 'Visible', opts.visible);
    projectMenu=uimenu(fig,'Text','Project');
    storageInspectorMenu=uimenu(projectMenu,'Text','Storage inspector...', ...
        'MenuSelectedFcn',@onStorageInspector);
    importSubjectMenu=uimenu(projectMenu,'Text','Import real subject...', ...
        'MenuSelectedFcn',@onImportSubject);
    root = uigridlayout(fig, [3 2]);
    root.RowHeight = {48, '1x', 34};
    root.ColumnWidth = {300, '1x'};
    root.Padding = [12 12 12 10];
    root.RowSpacing = 8;
    root.ColumnSpacing = 10;

    projectBar = uigridlayout(root, [1 8]);
    projectBar.Layout.Row = 1;
    projectBar.Layout.Column = [1 2];
    projectBar.ColumnWidth = {58, '1x', 100, 82, 78, 64, 78, 90};
    projectBar.Padding = [0 0 0 0];
    projectBar.ColumnSpacing = 6;
    uilabel(projectBar, 'Text', 'Project', 'FontWeight', 'bold');
    projectField = uieditfield(projectBar, 'text', 'Value', projectRoot, ...
        'Tooltip', 'Folder containing manifests and NHPulse outputs');
    newProjectButton = uibutton(projectBar,'Text','New project', ...
        'Tooltip','Import a prepared real subject or create a synthetic project', ...
        'ButtonPushedFcn',@onNewProject);
    newRunButton = uibutton(projectBar,'Text','New run','Enable','off', ...
        'Tooltip','Create an independent run using the selected synthetic run''s anatomy', ...
        'ButtonPushedFcn',@onNewRun);
    browseButton = uibutton(projectBar, 'push', 'Text', 'Browse...', ...
        'ButtonPushedFcn', @onBrowseProject);
    openButton = uibutton(projectBar, 'push', 'Text', 'Open', ...
        'ButtonPushedFcn', @onOpenProject);
    refreshButton = uibutton(projectBar, 'push', 'Text', 'Refresh', ...
        'ButtonPushedFcn', @onRefresh);
    folderButton = uibutton(projectBar, 'push', 'Text', 'Open folder', ...
        'ButtonPushedFcn', @onOpenProjectFolder);

    navigationPanel = uipanel(root, 'Title', 'Workflow');
    navigationPanel.Layout.Row = 2;
    navigationPanel.Layout.Column = 1;
    navigation = uigridlayout(navigationPanel, [8 1]);
    navigation.RowHeight = {20, 30, 20, 30, 20, '1x', 112, 68};
    navigation.Padding = [10 8 10 10];
    navigation.RowSpacing = 5;
    navigation.Scrollable = 'on';
    uilabel(navigation, 'Text', 'Subject', 'FontWeight', 'bold');
    subjectDropDown = uidropdown(navigation, 'Items', {'All subjects'}, ...
        'ValueChangedFcn', @onSubjectChanged);
    uilabel(navigation, 'Text', 'Run', 'FontWeight', 'bold');
    runDropDown = uidropdown(navigation, 'Items', {'No registered runs'}, ...
        'ValueChangedFcn', @onRunChanged);
    uilabel(navigation, 'Text', 'Stage', 'FontWeight', 'bold');
    workflowList = uilistbox(navigation, ...
        'Items', {workflow.name}, 'Value', workflow(1).name, ...
        'ValueChangedFcn', @onWorkflowChanged);
    objectiveArea = uitextarea(navigation, 'Editable', 'off', ...
        'Value', {workflow(1).description}, ...
        'BackgroundColor', [0.98 0.98 0.98]);
    stageActions = uigridlayout(navigation, [2 2]);
    stageActions.ColumnWidth = {'1x', 104};
    stageActions.Padding = [0 0 0 0];
    stageActions.ColumnSpacing = 6;
    launchButton = uibutton(stageActions, 'push', 'Text', 'Select a run', ...
        'Enable', 'off', 'ButtonPushedFcn', @onLaunchStage);
    launchButton.Layout.Row = 1; launchButton.Layout.Column = [1 2];
    viewStageButton = uibutton(stageActions,'push','Text','View saved fit check', ...
        'Enable','off','ButtonPushedFcn',@onViewSavedStage);
    viewStageButton.Layout.Row = 2; viewStageButton.Layout.Column = 1;
    settingsButton = uibutton(stageActions, 'push', 'Text', 'Settings...', ...
        'Enable', 'off', 'ButtonPushedFcn', @onStageSettings);
    settingsButton.Layout.Row = 2; settingsButton.Layout.Column = 2;
    navigationPanel.AutoResizeChildren = 'off';
    navigationPanel.SizeChangedFcn = @onNavigationResize;
    onNavigationResize();

    workspaceTabs=uitabgroup(root);
    workspaceTabs.Layout.Row=2; workspaceTabs.Layout.Column=2;
    artifactsTab=uitab(workspaceTabs,'Title','Artifacts');
    resultsTab=uitab(workspaceTabs,'Title','Results');
    artifactPanel = uipanel(artifactsTab, 'Title', 'Artifacts');
    artifactContainer=uigridlayout(artifactsTab,[1 1]);
    artifactContainer.Padding=[0 0 0 0];
    artifactPanel.Parent=artifactContainer;
    results=nhpulseResultsPanel(resultsTab);
    activityTab=uitab(workspaceTabs,'Title','Activity');
    activity=nhpulseActivityPanel(activityTab,@onCancelOperation);
    artifactGrid = uigridlayout(artifactPanel, [3 1]);
    artifactGrid.RowHeight = {30, '1x', 38};
    artifactGrid.Padding = [10 8 10 10];
    summaryLabel = uilabel(artifactGrid, 'Text', 'Open a project to begin.', ...
        'FontWeight', 'bold');
    artifactTable = uitable(artifactGrid, 'Data', emptyArtifactTable(), ...
        'ColumnEditable', false, ...
        'ColumnWidth', {105, 155, 230, 100, 'auto'}, ...
        'CellSelectionCallback', @onArtifactSelected);
    artifactActions = uigridlayout(artifactGrid, [1 4]);
    artifactActions.ColumnWidth = {150, 150, 180, '1x'};
    artifactActions.Padding = [0 0 0 0];
    inspectButton = uibutton(artifactActions, 'push', ...
        'Text', 'Inspect selected', 'Enable', 'off', ...
        'ButtonPushedFcn', @onInspectArtifact);
    artifactFolderButton = uibutton(artifactActions, 'push', ...
        'Text', 'Open file folder', 'Enable', 'off', ...
        'ButtonPushedFcn', @onOpenArtifactFolder);
    importButton = uibutton(artifactActions, 'push', ...
        'Text', 'Import existing outputs', 'Enable', 'off', ...
        'ButtonPushedFcn', @onImportLegacy);
    selectedPathLabel = uilabel(artifactActions, 'Text', '', ...
        'HorizontalAlignment', 'right');

    statusLabel = uilabel(root, 'Text', 'Ready', ...
        'FontColor', [0.25 0.25 0.25]);
    statusLabel.Layout.Row = 3;
    statusLabel.Layout.Column = [1 2];

    state = struct('options', opts, 'project', [], 'workflow', workflow, ...
        'runMap', zeros(0, 1), 'selectedArtifactRow', [], ...
        'artifactRows', repmat(emptyArtifact(), 0, 1), ...
        'stageConfigs', struct(), 'stageSettingInfo', struct(), ...
        'runSettings',struct('runId',{},'manifestFile',{},'stageConfigs',{},'stagePresets',{}), ...
        'settingsRunId','','settingsManifestFile','', ...
        'preferences',struct('confirmStageLaunches',true),'legacySettings',struct(), ...
        'sessionSaveAllowed',true, ...
        'contentVerified', false);
    fig.UserData = state;
    fig.CloseRequestFcn = @onClose;

    app = struct('Figure', fig, 'ProjectField', projectField, ...
        'SubjectDropDown', subjectDropDown, 'RunDropDown', runDropDown, ...
        'WorkflowList', workflowList, 'ArtifactTable', artifactTable, ...
        'LaunchButton', launchButton, 'SettingsButton', settingsButton, ...
        'RefreshButton', refreshButton, ...
        'ImportButton', importButton, 'StatusLabel', statusLabel);
    app.SetStageSettings = @setStageSettings;
    app.GetContext = @selectedContext;
    setappdata(fig,'nhpulseGetContext',@selectedContext);
    app.ViewStageButton = viewStageButton;
    app.NewProjectButton = newProjectButton;
    app.NewRunButton = newRunButton;
    app.CreateSyntheticRun = @createSyntheticRun;
    app.ImportSubjectMenu=importSubjectMenu;
    app.ImportSubject=@importSubject;
    app.WorkspaceTabs=workspaceTabs;
    app.Results=results;
    app.Activity=activity;
    app.StorageInspectorMenu=storageInspectorMenu;
    app.OpenProject=@openProject;
    setappdata(fig,'nhpulseOpenProject',@openProject);
    setappdata(fig,'nhpulseApplication',app);
    refreshProject(false);

    function onStorageInspector(~,~)
        inspector=getappdata(fig,'nhpulseStorageInspector');
        if ~isstruct(inspector)||~isscalar(inspector)||~isfield(inspector,'Figure')||~isgraphics(inspector.Figure,'figure')
            windows=findall(groot,'Type','figure','Tag','nhpulseStorageInspector');
            inspector=[];
            for k=1:numel(windows)
                candidate=getappdata(windows(k),'nhpulseInspector');
                if isstruct(candidate)&&isscalar(candidate)&&isfield(candidate,'Figure')&&isgraphics(candidate.Figure,'figure')
                    inspector=candidate; break;
                end
            end
        end
        if isstruct(inspector)&&isscalar(inspector)&&isfield(inspector,'Figure')&&isgraphics(inspector.Figure,'figure')
            if isfield(inspector,'SetOpenProjectFcn'), inspector.SetOpenProjectFcn(@openFromInspector); end
            setappdata(fig,'nhpulseStorageInspector',inspector);
            if strcmp(fig.Visible,'on'), inspector.Figure.Visible='on'; figure(inspector.Figure); end
            return;
        end
        inspector=nhpulseStorageInspector(projectField.Value,'visible',char(fig.Visible),'openProjectFcn',@openFromInspector);
        setappdata(fig,'nhpulseStorageInspector',inspector);
    end

    function opened=openFromInspector(target)
        if ~isgraphics(fig)
            opened=nhpulseApp(target.projectRoot,'visible',opts.visible);
            opened.OpenProject(target.projectRoot,'runId',target.runId,'manifestFile',target.manifestFile, ...
                'subjectId',target.subjectId,'artifactId',target.artifactId); return;
        end
        openProject(target.projectRoot,'runId',target.runId,'manifestFile',target.manifestFile, ...
            'subjectId',target.subjectId,'artifactId',target.artifactId);
        opened=app;
    end

    function openProject(folder,varargin)
        if ~isempty(activeOperation)||strcmp(openButton.Enable,'off')
            error('nhpulseApp:Busy','Finish or cancel the current operation before switching projects.');
        end
        p=inputParser;
        for name={'runId','manifestFile','subjectId','artifactId'}, addParameter(p,name{1},'',@(x) ischar(x)||isstring(x)); end
        parse(p,varargin{:}); target=p.Results;
        folder=nhpulseStorageInternal('canonical',folder);
        nhpulseStorageInternal('assertProject',folder);
        if ~isfolder(folder), error('nhpulseApp:ProjectMissing','Project folder not found: %s',folder); end
        projectField.Value=folder; refreshProject(false);
        state=fig.UserData;
        if isempty(state.project)||~nhpulseStorageInternal('same',state.project.projectRoot,folder)
            error('nhpulseApp:OpenFailed','Could not open project: %s. %s',folder,statusLabel.Text);
        end
        if ~isempty(target.subjectId)
            restoreSubjectSelection(struct('subject',char(target.subjectId))); updateRunSelector();
        end
        if ~isempty(target.runId)
            restoreRunSelection(struct('runId',char(target.runId),'manifestFile',char(target.manifestFile)));
            run=selectedRun();
            if isempty(run)||~strcmp(run.runId,target.runId)|| ...
                    (~isempty(target.manifestFile)&&~nhpulseStorageInternal('same',run.manifestFile,target.manifestFile))
                error('nhpulseApp:RunMissing','Requested run is no longer present in this project.');
            end
        end
        syncRunSettings(); updateArtifactTable(); updateWorkflow(); updateSummary();
        if ~isempty(target.artifactId)
            state=fig.UserData; row=find(strcmp({state.artifactRows.artifactId},target.artifactId),1);
            if ~isempty(row)
                onArtifactSelected(artifactTable,struct('Indices',[row 1]));
                try, artifactTable.Selection=[row 1]; catch, end
            end
            workspaceTabs.SelectedTab=artifactsTab;
        end
        saveSession(); setStatus(['Opened ' folder]);
    end

    function onBrowseProject(~, ~)
        selected = uigetdir(projectField.Value, 'Select NHPulse project root');
        if isequal(selected, 0), return; end
        projectField.Value = selected;
        refreshProject(true);
    end

    function onNewProject(~,~)
        choice=uiconfirm(fig,'Choose the starting anatomy for this project.', ...
            'New project','Options',{'Real subject','Synthetic demo','Cancel'}, ...
            'DefaultOption',1,'CancelOption',3);
        if strcmp(choice,'Real subject'), onImportSubject([],[]); return; end
        if ~strcmp(choice,'Synthetic demo'), return; end
        request=nhpulseNewSyntheticRunDialog('newProject',defaultProjectRoot(), ...
            'nhpulseSyntheticDemo');
        if request.accepted, createSyntheticRun(request); end
    end

    function onImportSubject(~,~)
        request=nhpulseImportSubjectDialog(defaultProjectRoot());
        if request.accepted
            try, importSubject(request);
            catch ME, uialert(fig,ME.message,'Could not import subject'); end
        end
    end

    function output=importSubject(request)
        setBusy(true,'Importing and verifying real-subject inputs...');
        cleanup=onCleanup(@() setBusy(false,''));
        setupContext=struct('projectRoot','','runId','setup','manifestFile','');
        beginOperation('Real-subject import',request,setupContext);
        operationCleanup=onCleanup(@() finishOperation('interrupted'));
        try
            output=nhpulseImportSubjectProject(request.projectRoot,request.inputs, ...
                'subjectId',request.subjectId,'runLabel',request.runLabel);
            projectField.Value=output.context.projectRoot;
            refreshProject(false);
            selection=struct('subject',request.subjectId,'runId',output.context.runId, ...
                'manifestFile',output.context.manifestFile,'workflowKey','scalp');
            restoreSubjectSelection(selection); updateRunSelector(); restoreRunSelection(selection);
            syncRunSettings();
            setStageSettings('design',struct('usePhoneScan',output.context.metadata.usePhoneScan));
            setStageSettings('modeling',struct('mode','roast','activeElectrodeCount',8));
            setStageSettings('layout',struct('nElectrodes',16));
            setStageSettings('fiducials',struct('fiducialLabels',{{'Nas','Lpa','Rpa','Loc','Roc','Ini'}}));
            updateArtifactTable(); updateWorkflow(); restoreWorkflowSelection(selection); updateSummary(); saveSession();
            finishOperation('completed'); setStatus('Real-subject inputs imported. Build the scalp model next.');
        catch ME
            finishOperation('failed',ME); rethrow(ME);
        end
        clear operationCleanup;
    end

    function onNewRun(~,~)
        run=selectedRun();
        if isempty(run), return; end
        context=selectedContext();
        request=nhpulseNewSyntheticRunDialog('newRun',context.projectRoot,runSubject(run));
        if request.accepted, createSyntheticRun(request); end
    end

    function output=createSyntheticRun(request)
        previousFigures=findall(groot,'Type','figure');
        output=[];
        if ~isfield(request,'accepted') || ~request.accepted, return; end
        qcVisibility=nhpulseDeferQcFigures();
        source=[];
        if strcmp(request.mode,'newRun'), source=selectedContext(); end
        setBusy(true,'Creating synthetic project/run...');
        cleanup=onCleanup(@() setBusy(false,''));
        setupContext=struct('projectRoot','','runId','setup','manifestFile','');
        beginOperation('Synthetic project setup',request,setupContext);
        operationCleanup=onCleanup(@() finishOperation('interrupted'));
        try
            acsReportOperationProgress('Creating synthetic anatomy and registered inputs...');
            output=nhpulseCreateSyntheticRun(request.projectRoot,'mode',request.mode, ...
                'subjectId',request.subjectId,'runLabel',request.runLabel, ...
                'preset',request.preset,'buildScalp',request.buildScalp, ...
                'showFigures',request.showFigures,'sourceContext',source);
            projectField.Value=output.context.projectRoot;
            refreshProject(false);
            selection=struct('subject',output.config.subjectId, ...
                'runId',output.context.runId,'manifestFile',output.context.manifestFile);
            restoreSubjectSelection(selection); updateRunSelector(); restoreRunSelection(selection);
            syncRunSettings();
            if request.buildScalp, selection.workflowKey='crop'; else, selection.workflowKey='scalp'; end
            updateArtifactTable(); updateWorkflow(); restoreWorkflowSelection(selection); updateSummary();
            saveSession();
            collectResults(previousFigures,'Synthetic inputs and scalp');
            finishOperation('completed');
            setStatus(sprintf('Created %s. Preset: %s.',request.runLabel,output.config.preset));
        catch ME
            if isCancellationError(ME), finishOperation('cancelled',ME);
            else, finishOperation('failed',ME); end
            clear qcVisibility;
            setStatus(['Setup failed: ' ME.message]);
            if strcmp(fig.Visible,'on'), uialert(fig,ME.message,'Could not create run'); end
            rethrow(ME);
        end
        clear qcVisibility;
        clear operationCleanup;
    end

    function onOpenProject(~, ~)
        refreshProject(true);
    end

    function onRefresh(~, ~)
        refreshProject(false);
    end

    function refreshProject(showErrors, verifyOverride)
        if nargin < 2
            verifyNow = opts.verifyContent;
        else
            verifyNow = logical(verifyOverride);
        end
        previousSelection = captureProjectSelection();
        saveSession();
        setBusy(true, 'Reading project manifests and artifact status...');
        cleanup = onCleanup(@() setBusy(false, ''));
        try
            project = nhpulseOpenProject(projectField.Value, ...
                'verifyContent', verifyNow, ...
                'discoverLegacy', false, 'verbose', false);
            scanLegacy = strcmp(opts.discoverLegacy, 'always') || ...
                (strcmp(opts.discoverLegacy, 'auto') && isempty(project.runs));
            if scanLegacy
                setStatus('Checking for existing unregistered outputs...');
                drawnow limitrate;
                project = nhpulseOpenProject(projectField.Value, ...
                    'verifyContent', verifyNow, ...
                    'discoverLegacy', true, 'verbose', false);
            end
            projectField.Value = project.projectRoot;
            title=nameForDisplay(project.projectRoot,'project','project','');
            fig.Name='NHPulse Project';
            if ~isempty(title), fig.Name=['NHPulse Project - ' title]; end
            state = fig.UserData;
            changedProject = isempty(state.project) || ...
                ~pathMask({state.project.projectRoot},project.projectRoot);
            if changedProject
                results.Clear();
                state.stageConfigs = struct();
                state.stageSettingInfo = struct();
                state.runSettings=struct('runId',{},'manifestFile',{},'stageConfigs',{},'stagePresets',{});
                state.settingsRunId=''; state.settingsManifestFile='';
                state.preferences=struct('confirmStageLaunches',true);
                state.legacySettings=struct();
                state.sessionSaveAllowed = true;
                previousSelection = struct();
                if opts.persistSession
                    try
                        saved = nhpulseAppSession('load',project.projectRoot);
                        previousSelection = saved.selection;
                        state.runSettings=saved.runSettings;
                        state.legacySettings=saved.legacySettings;
                        if isfield(saved.preferences,'confirmStageLaunches')
                            state.preferences.confirmStageLaunches=logical(saved.preferences.confirmStageLaunches);
                        elseif isfield(saved.stageConfigs,'design') && ...
                                isfield(saved.stageConfigs.design,'confirmStageLaunches')
                            state.preferences.confirmStageLaunches=logical(saved.stageConfigs.design.confirmStageLaunches);
                        end
                    catch sessionError
                        state.sessionSaveAllowed = false;
                        warning('nhpulseApp:SessionLoadFailed','%s',sessionError.message);
                    end
                end
            end
            state.project = project;
            state.contentVerified = verifyNow;
            state.selectedArtifactRow = [];
            fig.UserData = state;
            updateSubjectSelector();
            restoreSubjectSelection(previousSelection);
            updateRunSelector();
            restoreRunSelection(previousSelection);
            syncRunSettings();
            updateArtifactTable();
            updateWorkflow();
            restoreWorkflowSelection(previousSelection);
            updateSummary();
            summaryLabel.Tooltip = '';
            setStatus(sprintf('Opened %s', project.projectRoot));
            saveSession();
        catch ME
            fprintf(2, 'NHPulse app could not open project:\n%s\n', ...
                getReport(ME, 'extended', 'hyperlinks', 'off'));
            clearProjectDisplay();
            summaryLabel.Tooltip = ME.message;
            if showErrors && strcmp(fig.Visible, 'on')
                uialert(fig, ME.message, 'Could not open project');
            end
            setStatus(['Open failed: ' ME.message]);
        end
        clear cleanup
    end

    function selection = captureProjectSelection()
        selection = struct('subject', '', 'runId', '', 'manifestFile', '', ...
            'workflowKey',workflow(selectedWorkflowIndex()).key);
        if isgraphics(subjectDropDown) && ~isempty(subjectDropDown.Value)
            selection.subject = char(subjectDropDown.Value);
        end
        run = selectedRun();
        if ~isempty(run)
            selection.runId = run.runId;
            selection.manifestFile = run.manifestFile;
        end
    end

    function restoreSubjectSelection(selection)
        if isfield(selection,'subject') && ~isempty(selection.subject) && ...
                any(strcmp(subjectDropDown.ItemsData, selection.subject))
            subjectDropDown.Value = selection.subject;
        end
    end

    function restoreRunSelection(selection)
        if ~isfield(selection,'runId') || isempty(selection.runId), return; end
        state = fig.UserData;
        for itemIndex = 1:numel(state.runMap)
            runIndex = state.runMap(itemIndex);
            if runIndex <= 0, continue; end
            run = state.project.runs(runIndex);
            manifestMatches = ~isfield(selection,'manifestFile') || isempty(selection.manifestFile);
            if ~manifestMatches
                savedPath = selection.manifestFile;
                if isempty(regexp(savedPath,'^([A-Za-z]:[\\/]|[\\/])','once'))
                    savedPath = fullfile(state.project.projectRoot,savedPath);
                end
                manifestMatches = pathMask({run.manifestFile},savedPath);
            end
            if strcmp(run.runId, selection.runId) && manifestMatches
                runDropDown.Value = runDropDown.Items{itemIndex};
                return;
            end
        end
    end

    function updateSubjectSelector()
        state = fig.UserData;
        subjects = cell(numel(state.project.runs), 1);
        for i = 1:numel(state.project.runs)
            subjects{i} = runSubject(state.project.runs(i));
        end
        legacySubjects = arrayfun(@legacySubject, ...
            state.project.legacyArtifacts, 'UniformOutput', false);
        subjects = [subjects; legacySubjects(:)];
        subjects = subjects(~strcmp(subjects, 'Unspecified'));
        subjects = unique(subjects, 'stable');
        labels=subjects;
        for s=1:numel(subjects)
            for r=1:numel(state.project.runs)
                run=state.project.runs(r);
                if strcmp(runSubject(run),subjects{s})
                    labels{s}=nameForDisplay(run.manifest.projectRoot,'subject',subjects{s},subjects{s}); break;
                end
            end
        end
        subjectDropDown.ItemsData={};
        subjectDropDown.Items = [{'All subjects'}; labels(:)];
        subjectDropDown.ItemsData = [{'All subjects'}; subjects(:)];
        subjectDropDown.Value = 'All subjects';
    end

    function onSubjectChanged(~, ~)
        updateRunSelector();
        syncRunSettings();
        updateArtifactTable();
        updateWorkflow();
        updateSummary();
        saveSession();
    end

    function updateRunSelector()
        state = fig.UserData;
        indices = (1:numel(state.project.runs)).';
        if ~strcmp(subjectDropDown.Value, 'All subjects')
            keep = arrayfun(@(x) strcmp(runSubject(x), ...
                subjectDropDown.Value), state.project.runs);
            indices = indices(keep(:));
        end
        legacy = filteredLegacyArtifacts();
        if ~isempty(legacy)
            indices(end + 1, 1) = 0;
        end
        state.runMap = indices;
        fig.UserData = state;
        if isempty(indices)
            runDropDown.Items = {'No registered runs'};
            runDropDown.Value = 'No registered runs';
            runDropDown.Enable = 'off';
            return;
        end
        labels = cell(numel(indices), 1);
        for i = 1:numel(indices)
            if indices(i) == 0
                labels{i} = sprintf('Unregistered outputs  [%d files]', ...
                    numel(legacy));
            else
                run = state.project.runs(indices(i));
                label=nameForDisplay(run.manifest.projectRoot,'run',run.runId,run.runLabel);
                labels{i} = sprintf('%s  [%s]', label, run.runId);
            end
        end
        runDropDown.Items = labels;
        runDropDown.Value = labels{1};
        runDropDown.Enable = 'on';
    end

    function onRunChanged(~, ~)
        state = fig.UserData;
        state.selectedArtifactRow = [];
        fig.UserData = state;
        syncRunSettings();
        updateArtifactTable();
        updateWorkflow();
        updateSummary();
        saveSession();
    end

    function run = selectedRun()
        state = fig.UserData;
        run = [];
        if isempty(state.project) || isempty(state.runMap) || ...
                strcmp(runDropDown.Value, 'No registered runs')
            return;
        end
        item = find(strcmp(runDropDown.Items, runDropDown.Value), 1);
        if isempty(item) || item > numel(state.runMap), return; end
        if state.runMap(item) == 0, return; end
        run = state.project.runs(state.runMap(item));
    end

    function tf = isLegacySelection()
        state = fig.UserData;
        tf = false;
        if isempty(state.runMap), return; end
        item = find(strcmp(runDropDown.Items, runDropDown.Value), 1);
        tf = ~isempty(item) && item <= numel(state.runMap) && ...
            state.runMap(item) == 0;
    end

    function context = selectedContext()
        run = selectedRun();
        if isempty(run)
            error('nhpulseApp:NoRunSelected', ...
                'Select a registered run before launching a stage.');
        end
        context = nhpulseCreateProjectContext(run.manifest.projectRoot, run.runId, ...
            'runLabel', run.runLabel, 'metadata', run.manifest.metadata, ...
            'manifestFile', run.manifestFile);
    end

    function updateArtifactTable()
        state = fig.UserData;
        run = selectedRun();
        rows = repmat(emptyArtifact(), 0, 1);
        if ~isempty(run)
            mask = strcmp({state.project.artifacts.runId}, run.runId) & ...
                pathMask({state.project.artifacts.manifestFile}, ...
                run.manifestFile);
            rows = state.project.artifacts(mask);
        elseif isLegacySelection()
            rows = legacyRows(filteredLegacyArtifacts());
        end
        state.artifactRows = rows;
        state.selectedArtifactRow = [];
        fig.UserData = state;
        if isempty(rows)
            artifactTable.Data = emptyArtifactTable();
        else
            data = cell(numel(rows), 5);
            for i = 1:numel(rows)
                statusText = rows(i).status;
                if strcmp(statusText, 'current') && ~state.contentVerified
                    statusText = 'current (unchecked)';
                end
                label=rows(i).label;
                if ~isempty(run)
                    label=nameForDisplay(run.manifest.projectRoot,'artifact',[run.runId ':' rows(i).artifactId],label);
                end
                data(i, :) = {rows(i).stage, shortType(rows(i).type), ...
                    label, statusText, rows(i).path};
            end
            artifactTable.Data = cell2table(data, 'VariableNames', ...
                {'Stage', 'Type', 'Label', 'Status', 'Path'});
        end
        inspectButton.Enable = 'off';
        artifactFolderButton.Enable = 'off';
        importButton.Enable = onOff(isLegacySelection() && ~isempty(rows));
        selectedPathLabel.Text = '';
        styleArtifactRows(rows);
    end

    function styleArtifactRows(rows)
        removeStyle(artifactTable);
        for i = 1:numel(rows)
            switch rows(i).status
                case 'current'
                    color = [0.90 0.97 0.91];
                case {'stale', 'incompatible'}
                    color = [1.00 0.94 0.82];
                case 'missing'
                    color = [1.00 0.88 0.88];
                case 'unregistered'
                    color = [0.91 0.94 0.98];
                otherwise
                    continue;
            end
            addStyle(artifactTable, uistyle('BackgroundColor', color), ...
                'row', i);
        end
    end

    function onArtifactSelected(~, event)
        state = fig.UserData;
        if isempty(event.Indices)
            state.selectedArtifactRow = [];
            inspectButton.Enable = 'off';
            artifactFolderButton.Enable = 'off';
            selectedPathLabel.Text = '';
        else
            state.selectedArtifactRow = event.Indices(1, 1);
            artifact = state.artifactRows(state.selectedArtifactRow);
            inspectButton.Enable = onOff(canInspect(artifact.type));
            artifactFolderButton.Enable = 'on';
            selectedPathLabel.Text = artifact.artifactId;
            if ~strcmp(artifact.status, 'current') && ~isempty(artifact.messages)
                setStatus(sprintf('%s: %s', upper(artifact.status), ...
                    strjoin(artifact.messages, '; ')));
            end
        end
        fig.UserData = state;
    end

    function onNavigationResize(~, ~)
        % Protect several visible stages; shrink the scrollable description first.
        fixedHeight = 20 + 30 + 20 + 30 + 20 + 68;
        available = navigationPanel.InnerPosition(4) - ...
            sum(navigation.Padding([2 4])) - 7 * navigation.RowSpacing - fixedHeight;
        minimumListHeight = max(84, 4 * workflowList.FontSize + 20);
        descriptionHeight = min(112, max(40, available - minimumListHeight));
        listHeight = max(minimumListHeight, available - descriptionHeight);
        navigation.RowHeight = {20, 30, 20, 30, 20, listHeight, descriptionHeight, 68};
    end

    function updateWorkflow()
        state = fig.UserData;
        run = selectedRun();
        displays = cell(numel(workflow), 1);
        for i = 1:numel(workflow)
            if ~stageApplies(workflow(i).key)
                status = 'Not applicable';
            elseif strcmp(workflow(i).key, 'design')
                status = 'Settings';
            elseif isLegacySelection()
                status = legacyStageStatus(filteredLegacyArtifacts(), workflow(i));
            else
                status = stageStatus(run, state.project, workflow(i));
            end
            displays{i} = sprintf('%s  [%s]', workflow(i).name, status);
        end
        previous = selectedWorkflowIndex();
        workflowList.Items = displays;
        workflowList.Value = displays{min(previous, numel(displays))};
        updateWorkflowSelection();
    end

    function onWorkflowChanged(~, ~)
        updateWorkflowSelection();
        saveSession();
    end

    function updateWorkflowSelection()
        idx = selectedWorkflowIndex();
        item = workflow(idx);
        objectiveArea.Value = splitlines(string(item.description));
        hasRun = ~isempty(selectedRun());
        newRunButton.Enable = onOff(hasRun);
        run=selectedRun();
        newRunButton.Tooltip='Create an independent run using the selected synthetic anatomy';
        if hasRun && isfield(run.manifest.metadata,'workflow') && strcmp(run.manifest.metadata.workflow,'realSubjectApplication')
            newRunButton.Enable='off';
            newRunButton.Tooltip='Use Project > Import real subject to create another real-subject run, or duplicate this project in the storage inspector';
        end
        launchButton.Text = item.buttonLabel;
        applicable = stageApplies(item.key);
        launchButton.Enable = onOff(hasRun && applicable && ~isempty(item.action));
        design = designConfig();
        viewStageButton.Visible = onOff(ismember(item.key,{'target','fitcheck','manufacturing'}));
        viewStageButton.Enable = 'off';
        viewStageButton.Text='View saved fit check';
        viewType='nhpulse.fitCheck';
        if strcmp(item.key,'target')
            viewStageButton.Text='Inspect saved targets';
            viewType='nhpulse.target';
        end
        if strcmp(item.key,'manufacturing')
            viewStageButton.Text='Inspect saved geometry';
            viewType='nhpulse.manufacturingGeometry';
        end
        if hasRun && ismember(item.key,{'target','fitcheck','manufacturing'})
            state=fig.UserData; run=selectedRun();
            present=strcmp({state.project.artifacts.runId},run.runId) & ...
                strcmp({state.project.artifacts.type},viewType) & ...
                strcmp({state.project.artifacts.manifestFile},run.manifestFile);
            viewStageButton.Enable=onOff(any(present));
        end
        if strcmp(item.key,'combined') && strcmp(design.capMode,'eegOnly')
            launchButton.Text = 'Build EEG-only layout';
        end
        settingsButton.Enable = onOff(hasRun && applicable && hasStageSettings(item.key));
        settingsButton.Text = settingsButtonText(item.key);
        if ~hasRun
            if isLegacySelection()
                launchButton.Text = 'Import outputs first';
            else
                launchButton.Text = 'Select a run';
            end
            settingsButton.Enable = 'off';
        end
    end

    function onStageSettings(~, ~)
        previousFigures=findall(groot,'Type','figure');
        idx = selectedWorkflowIndex();
        item = workflow(idx);
        if ~hasStageSettings(item.key), return; end
        state = fig.UserData;
        field = matlab.lang.makeValidName(item.key);
        current = struct();
        preset = nhpulseStageSettings(item.key).defaultPreset;
        if isfield(state.stageConfigs, field)
            current = state.stageConfigs.(field);
        end
        if strcmp(item.key,'design'), current=designConfig(); end
        if strcmp(item.key,'combined') && ~isfield(current,'nEeg')
            design=designConfig();
            if strcmp(design.capMode,'eegOnly'), current.nEeg=design.nEeg; end
        end
        if isfield(state.stageSettingInfo, field)
            preset = state.stageSettingInfo.(field).preset;
        end
        [updated, selection] = nhpulseEditStageSettings(item.key, current, ...
            'preset', preset);
        nhpulseRestoreAppFocus(fig,previousFigures);
        if ~selection.accepted, return; end
        setStageSettings(item.key,updated,selection.preset);
        setStatus(sprintf('%s settings: %s preset with current overrides', ...
            item.name, selection.presetLabel));
    end

    function setStageSettings(stageKey,config,preset)
        definition = nhpulseStageSettings(stageKey);
        if nargin < 3, preset=definition.defaultPreset; end
        [updated,info] = nhpulseResolveStageSettings(stageKey, ...
            'preset',preset,'overrides',config);
        state = fig.UserData;
        if strcmp(stageKey,'design')
            if isfield(config,'confirmStageLaunches')
                state.preferences.confirmStageLaunches=updated.confirmStageLaunches;
            else
                updated.confirmStageLaunches=state.preferences.confirmStageLaunches;
            end
        end
        field = matlab.lang.makeValidName(stageKey);
        state.stageConfigs.(field) = updated;
        state.stageSettingInfo.(field) = info;
        if strcmp(stageKey,'design') && isfield(config,'nEeg') && isfield(state.stageConfigs,'combined')
            state.stageConfigs.combined.nEeg=updated.nEeg;
        elseif strcmp(stageKey,'combined') && isfield(state.stageConfigs,'design') && ...
                strcmp(state.stageConfigs.design.capMode,'eegOnly')
            state.stageConfigs.design.nEeg=updated.nEeg;
        end
        fig.UserData = state;
        updateWorkflow();
        saveSession();
    end

    function tf = stageApplies(key)
        design = designConfig();
        tf = true;
        if startsWith(key,'phone') || strcmp(key,'electricalGeometry'), tf=design.usePhoneScan; end
        if strcmp(key,'implant'), tf = design.includeImplants; end
        if strcmp(design.capMode,'eegOnly') && ismember(key,{'target','layout','modeling','growth'})
            tf = false;
        end
    end

    function config = designConfig()
        state = fig.UserData;
        if isfield(state.stageConfigs,'design')
            config = state.stageConfigs.design;
        else
            config = nhpulseResolveStageSettings('design');
        end
        config.confirmStageLaunches=state.preferences.confirmStageLaunches;
    end

    function config = stageConfig(stageKey)
        state = fig.UserData;
        field = matlab.lang.makeValidName(stageKey);
        if isfield(state.stageConfigs, field)
            config = state.stageConfigs.(field);
        else
            [config, info] = nhpulseResolveStageSettings(stageKey);
            if strcmp(stageKey,'combined')
                design=designConfig();
                if strcmp(design.capMode,'eegOnly'), config.nEeg=design.nEeg; end
            end
            state.stageConfigs.(field) = config;
            state.stageSettingInfo.(field) = info;
            fig.UserData = state;
        end
    end

    function textValue = settingsButtonText(stageKey)
        textValue = 'Settings...';
        if ~hasStageSettings(stageKey), return; end
        state = fig.UserData;
        field = matlab.lang.makeValidName(stageKey);
        if isfield(state.stageSettingInfo, field)
            preset = state.stageSettingInfo.(field).preset;
        else
            preset = nhpulseStageSettings(stageKey).defaultPreset;
        end
        textValue = ['Settings: ' preset];
    end

    function idx = selectedWorkflowIndex()
        idx = 1;
        value = workflowList.Value;
        if isempty(value), return; end
        for j = 1:numel(workflow)
            if startsWith(value, [workflow(j).name '  [']) || ...
                    strcmp(value, workflow(j).name)
                idx = j;
                return;
            end
        end
    end

    function updateSummary()
        state = fig.UserData;
        run = selectedRun();
        if isempty(run)
            legacy = filteredLegacyArtifacts();
            if isLegacySelection()
                summaryLabel.Text = sprintf(['No registered run selected | ', ...
                    '%d unregistered artifact(s) found'], numel(legacy));
            else
                summaryLabel.Text = sprintf('%d run(s), %d unregistered file(s)', ...
                    numel(state.project.runs), ...
                    numel(state.project.legacyArtifacts));
            end
            return;
        end
        mask = strcmp({state.project.artifacts.runId}, run.runId) & ...
            pathMask({state.project.artifacts.manifestFile}, run.manifestFile);
        artifacts = state.project.artifacts(mask);
        current = nnz(strcmp({artifacts.status}, 'current'));
        attention = numel(artifacts) - current;
        if state.contentVerified
            summaryLabel.Text = sprintf( ...
                '%s | %d current artifact(s), %d needing attention', ...
                runSubject(run), current, attention);
        else
            summaryLabel.Text = sprintf([ ...
                '%s | %d graph-current artifact(s), %d needing attention | ', ...
                'content unchecked'], runSubject(run), current, attention);
        end
    end

    function onLaunchStage(~, ~)
        previousFigures=findall(groot,'Type','figure');
        % Specialized tools and command-line services may update manifests
        % while the app remains open. Refresh before resolving dependencies
        % so the table and the launch safety check use the same snapshot.
        refreshProject(false);
        idx = selectedWorkflowIndex();
        item = workflow(idx);
        if isempty(item.action), return; end
        impact=nhpulseStageImpact(selectedContext(),item.artifactKeys);
        design=designConfig();
        if item.modifiesArtifacts && strcmp(fig.Visible, 'on') && design.confirmStageLaunches
            [proceed,suppress]=nhpulseConfirmStageLaunch(item.name, ...
                [item.confirmation newline newline impact.message]);
            if ~proceed
                nhpulseRestoreAppFocus(fig,previousFigures);
                return;
            end
            if suppress
                design.confirmStageLaunches=false;
                setStageSettings('design',design);
            end
        end
        setBusy(true, ['Launching ' item.name '...']);
        finalStatus = 'Ready';
        cleanup = onCleanup(@() setBusy(false, 'Ready'));
        qcVisibility=nhpulseDeferQcFigures();
        configuration=struct();
        if hasStageSettings(item.key), configuration=stageConfig(item.key); end
        beginOperation(item.name,configuration);
        operationCleanup=onCleanup(@() finishOperation('interrupted'));
        try
            acsReportOperationProgress(impact.message);
            acsReportOperationProgress('Checking current inputs and launching the stage.');
            launchAction(item.action);
            acsReportOperationProgress('Refreshing registered outputs and collecting QC.');
            refreshProject(false);
            collectResults(previousFigures,item.name);
            clear qcVisibility;
            completed=finishOperation('completed');
            finalStatus=sprintf('%s completed in %.1f s.',item.name,completed.elapsedSeconds);
        catch ME
            if isCancellationError(ME)
                finishOperation('cancelled',ME);
                refreshProject(false);
                collectResults(previousFigures,item.name);
                finalStatus = [item.name ' canceled; existing and completed files were retained.'];
            elseif strcmp(fig.Visible, 'on')
                finishOperation('failed',ME);
                collectResults(previousFigures,item.name);
                finalStatus=[item.name ' failed. See Activity for details and the operation journal.'];
                if strcmp(ME.identifier, ...
                        'nhpulseResolveArtifact:ArtifactNotCurrent')
                    refreshProject(false, true);
                end
                uialert(fig, friendlyLaunchError(ME, item), ...
                    [item.name ' unavailable']);
            else
                finishOperation('failed',ME);
                collectResults(previousFigures,item.name);
                clear qcVisibility;
                rethrow(ME);
            end
        end
        clear operationCleanup;
        clear cleanup
        clear qcVisibility;
        nhpulseRestoreAppFocus(fig,previousFigures);
        if ~strcmp(finalStatus, 'Ready'), setStatus(finalStatus); end
    end

    function launchAction(action)
        context = selectedContext();
        design = designConfig();
        switch action
            case 'buildScalp'
                inputs=struct('anatomy',requireArtifact(context,{'anatomy'},{'nhpulse.anatomy'}), ...
                    'segmentation',requireArtifact(context,{'segmentation'},{'nhpulse.segmentation'}), ...
                    'surfaceMask',optionalArtifact(context,{'head-surface-mask'},{'nhpulse.surfaceMask'}));
                nhpulseServiceBuildScalp(context,inputs,stageConfig('scalp'));
            case {'phoneCrop','phoneFiducials','phoneRegistration','phoneObject','phoneWarp'}
                config=stageConfig(action); inputs=struct();
                switch action
                    case 'phoneCrop'
                        config.action='crop'; inputs.scan=requireArtifact(context,{'phone-scan'},{'nhpulse.phoneScan'});
                    case 'phoneFiducials'
                        config.action='fiducials'; inputs.scan=requireArtifact(context,{'phone-head'},{'nhpulse.phoneScan'});
                    case 'phoneRegistration'
                        config.action='register'; inputs.scan=requireArtifact(context,{'phone-head'},{'nhpulse.phoneScan'});
                        inputs.scalp=requireArtifact(context,{'full-head-scalp'},{'nhpulse.scalpModel'});
                        inputs.modelFiducials=requireArtifact(context,{'model-fiducials'},{'nhpulse.fiducials'});
                        inputs.phoneFiducials=requireArtifact(context,{'phone-fiducials'},{'nhpulse.fiducials'});
                    case 'phoneObject'
                        config.action='object'; inputs.registration=requireArtifact(context,{'phone-registration'},{'nhpulse.registration'});
                    case 'phoneWarp'
                        config.action='warp'; inputs.scalp=requireArtifact(context,{'full-head-scalp'},{'nhpulse.scalpModel'});
                        inputs.registration=requireArtifact(context,{'phone-registration'},{'nhpulse.registration'});
                        inputs.object=optionalArtifact(context,{'phone-object'},{'nhpulse.implantTrace'});
                end
                nhpulseServicePhoneScan(context,inputs,config);
            case 'electricalGeometry'
                inputs=struct('anatomy',requireArtifact(context,{'anatomy'},{'nhpulse.anatomy'}), ...
                    'segmentation',requireArtifact(context,{'segmentation'},{'nhpulse.segmentation'}), ...
                    'referenceScalp',requireArtifact(context,{'full-head-scalp'},{'nhpulse.scalpModel'}), ...
                    'scalp',requireArtifact(context,{'warped-scalp'},{'nhpulse.scalpModel'}));
                if design.includeImplants
                    inputs.implant=requireArtifact(context,{'implant-placement'},{'nhpulse.implantPlacement'});
                    inputs.printableScalp=requireArtifact(context,{'printable-scalp'},{'nhpulse.scalpModel'});
                end
                nhpulseServiceBuildElectricalGeometry(context,inputs,stageConfig('electricalGeometry'));
            case 'buildManufacturing'
                inputs=placementInputs(context,false);
                inputs.layout=requireArtifact(context,{'combined-layout'},{'nhpulse.combinedLayout'});
                manufacturingConfig=stageConfig('manufacturing');
                retentionMode='auto';
                if isfield(manufacturingConfig,'retentionMode')
                    retentionMode=manufacturingConfig.retentionMode;
                end
                inputs.retentionPlan=[];
                if strcmp(retentionMode,'required')
                    inputs.retentionPlan=requireArtifact(context,{'retention-plan'},{'nhpulse.retentionPlan'});
                elseif ~strcmp(retentionMode,'none')
                    inputs.retentionPlan=optionalArtifact(context,{'retention-plan'},{'nhpulse.retentionPlan'});
                end
                if isempty(inputs.retentionPlan)
                    setStatus('No current retention plan: manufacturing without Velcro anchors.');
                end
                nhpulseServiceBuildManufacturing(context,inputs,manufacturingConfig);
            case 'fitcheck'
                inputs = placementInputs(context,false);
                nhpulseServiceBuildFitCheck(context,inputs,stageConfig('fitcheck'));
            case 'candidateLayout'
                inputs = placementInputs(context,true);
                nhpulseServiceBuildCandidateLayout(context,inputs,stageConfig('layout'));
            case 'modeling'
                config=stageConfig('modeling');
                layout=requireArtifact(context,{'final-candidate-layout','candidate-layout'}, ...
                    {'nhpulse.candidateLayout'});
                segmentation=electricalSegmentation(context);
                target=requireArtifact(context,{'stimulation-target'},{'nhpulse.target'});
                count=nhpulseValidateModelingRequest(nhpulseServiceInternal('loadValue',layout),config);
                lfOptions=struct();
                if isfield(config,'leadFieldOptions'), lfOptions=config.leadFieldOptions; end
                if strcmpi(config.mode,'roast')
                    model=config.electrodeModel;
                    synthetic=(isfield(context.metadata,'configurationPreset') && ...
                        startsWith(lower(char(context.metadata.configurationPreset)),'synthetic')) || ...
                        (isfield(context.metadata,'workflow') && ...
                        contains(lower(char(context.metadata.workflow)),'synthetic'));
                    if strcmpi(model,'auto') && synthetic, model='syntheticDemo'; end
                    if ~isfield(lfOptions,'electrodeModel'), lfOptions.electrodeModel=model; end
                end
                lf=optionalArtifact(context,{'final-lead-field'},{'nhpulse.leadField'});
                reuse=~isempty(lf) && ~config.force;
                if reuse
                    reuse=nhpulseLeadFieldProductsAvailable(nhpulseServiceInternal('loadValue',lf));
                end
                if reuse
                    reuse=isfield(lf.artifact.metadata,'mode') && ...
                        strcmpi(lf.artifact.metadata.mode,config.mode) && ...
                        isfield(lf.artifact.metadata,'engineOptions') && ...
                        isequaln(lf.artifact.metadata.engineOptions, ...
                            nhpulseServiceInternal('options',lfOptions));
                    references=lf.artifact.parents;
                    reuse=reuse && any(arrayfun(@(parent) ...
                        strcmp(parent.role,'candidateLayout') && ...
                        isequaln(parent.recordedFingerprint,layout.artifact.contentFingerprint),references));
                end
                if ~reuse
                    acsReportOperationProgress(sprintf(['Generating %s lead field for %d candidates. A real ROAST solve needs up to %d electrode-reference solves; each can take many minutes. Meshing adds further time.'],config.mode,count,count-1));
                    drawnow;
                    [~,token]=fileparts(tempname);
                    lfConfig=struct('mode',config.mode,'force',config.force, ...
                        'artifactKey','final-lead-field','simulationTag',['nhp_lf_' token(end-11:end)]);
                    lfConfig.engineOptions=lfOptions;
                    solved=nhpulseServiceGenerateLeadField(context, ...
                        struct('layout',layout,'segmentation',segmentation),lfConfig);
                    lf=solved.artifacts.leadField;
                end
                acsReportOperationProgress('Optimizing currents and active contacts on the fixed candidate layout; this stage does not grow candidates.');
                config.leadFieldMode=config.mode;
                nhpulseServiceOptimizeMontage(context, ...
                    struct('layout',layout,'leadField',lf,'target',target),config);
            case 'candidateGrowth'
                inputs=struct('layout',requireArtifact(context,{'candidate-layout'},{'nhpulse.candidateLayout'}), ...
                    'segmentation',electricalSegmentation(context), ...
                    'target',requireArtifact(context,{'stimulation-target'},{'nhpulse.target'}), ...
                    'anatomicalExclusion',optionalArtifact(context,{'anatomical-exclusions'},{'nhpulse.exclusion'}), ...
                    'leadField',optionalArtifact(context,{'final-lead-field'},{'nhpulse.leadField'}));
                config=stageConfig('growth'); config.modeling=stageConfig('modeling');
                nhpulseServiceRunCandidateGrowth(context,inputs,config);
            case 'crop'
                scalpKeys={'full-head-scalp'};
                if design.usePhoneScan, scalpKeys={'warped-scalp'}; end
                scalp = requireArtifact(context, scalpKeys, ...
                    {'nhpulse.scalpModel'});
                nhpulseServiceCropScalp(context, struct('scalp', scalp), ...
                    stageConfig('crop'));
            case 'exclusions'
                scalp = requireArtifact(context, {'printable-scalp'}, ...
                    {'nhpulse.scalpModel'});
                nhpulseServiceDefineExclusions(context, struct('scalp', scalp), ...
                    stageConfig('exclusions'));
            case 'fiducials'
                scalp = requireArtifact(context, {'full-head-scalp'}, ...
                    {'nhpulse.scalpModel'});
                nhpulseServiceDefineFiducials(context, struct('scalp', scalp), ...
                    stageConfig('fiducials'));
            case 'target'
                anatomy = requireArtifact(context, {'anatomy'}, {'nhpulse.anatomy'});
                segmentation = requireArtifact(context, {'segmentation'}, ...
                    {'nhpulse.segmentation'});
                nhpulseServiceSelectTarget(context, struct('anatomy', anatomy, ...
                    'segmentation', segmentation), stageConfig('target'));
            case 'headpost'
                if ~design.includeImplants, return; end
                scalp = requireArtifact(context, {'printable-scalp'}, ...
                    {'nhpulse.scalpModel'});
                segmentation = requireArtifact(context, {'segmentation'}, ...
                    {'nhpulse.segmentation'});
                implantConfig = stageConfig('implant');
                synthetic = (isfield(context.metadata,'configurationPreset') && ...
                        startsWith(lower(char(context.metadata.configurationPreset)),'synthetic')) || ...
                        (isfield(context.metadata,'workflow') && ...
                        contains(lower(char(context.metadata.workflow)),'synthetic'));
                trace = [];
                if strcmp(implantConfig.traceMode,'file')
                    [name,folder] = uigetfile({'*.mat','Headpost trace MAT product'}, ...
                        'Select headpost trace');
                    if isequal(name,0), return; end
                    [~,trace] = nhpulseServiceInternal('record',context,'implant-trace', ...
                        'nhpulse.implantTrace',fullfile(folder,name), ...
                        'label','User-supplied headpost trace');
                elseif strcmp(implantConfig.traceMode,'auto') && synthetic
                    prepared=nhpulseServicePrepareSyntheticImplantTrace(context,struct('scalp',scalp));
                    trace=prepared.artifacts.trace;
                    if ~isfield(implantConfig,'placementOptions')
                        implantConfig.placementOptions=struct();
                    end
                    if ~isfield(implantConfig.placementOptions,'meshScale')
                        implantConfig.placementOptions.meshScale=prepared.result.workflowConfig.demoHeadpostScale;
                    end
                elseif strcmp(implantConfig.traceMode,'auto')
                    trace = optionalArtifact(context, {'implant-trace'}, {'nhpulse.implantTrace'});
                    object=optionalArtifact(context,{'phone-object'},{'nhpulse.implantTrace'});
                    if isempty(trace) && design.usePhoneScan && ~isempty(object)
                        source=requireArtifact(context,{'full-head-scalp'},{'nhpulse.scalpModel'});
                        prepared=nhpulseServicePhoneScan(context, ...
                            struct('object',object,'scalp',scalp,'referenceScalp',source), ...
                            struct('action','keepout','showFigures',false,'saveFigures',false));
                        trace=prepared.artifacts.product;
                    end
                end
                if ~isfield(implantConfig, 'placementOptions')
                    implantConfig.placementOptions = struct('reuseExistingPose', true);
                elseif ~isfield(implantConfig.placementOptions, 'reuseExistingPose')
                    implantConfig.placementOptions.reuseExistingPose = true;
                end
                nhpulseServicePlaceHeadpost(context, struct('source', trace, ...
                    'scalp', scalp, 'segmentation', segmentation), implantConfig);
            case 'finalLayout'
                if ~strcmp(design.capMode,'eegOnly')
                    montage=requireArtifact(context,{'optimized-montage'},{'nhpulse.optimizedMontage'});
                    references=montage.artifact.parents;
                    index=find(strcmp({references.role},'candidateLayout'),1);
                    if isempty(index)
                        error('nhpulseApp:MontageLayoutMissing','The montage has no registered candidate-layout parent. Rerun optimization.');
                    end
                    layout=nhpulseResolveArtifact(context,references(index).artifactId, ...
                        'expectedType','nhpulse.candidateLayout');
                    inputs=placementInputs(context,false);
                    inputs.layout=layout; inputs.montage=montage;
                    config=stageConfig('combined');
                    if isfield(config,'eegPlacementMode') && ~strcmp(config.eegPlacementMode,'uniform')
                        inputs.fiducials=optionalArtifact(context,{'model-fiducials'},{'nhpulse.fiducials'});
                    end
                    value=nhpulseServiceInternal('loadValue',montage);
                    config.nTes=numel(value.selectedNames);
                    nhpulseServiceBuildCombinedLayout(context,inputs,config);
                    return;
                end
                anatomy = requireArtifact(context, {'anatomy'}, {'nhpulse.anatomy'});
                segmentation = requireArtifact(context,{'segmentation'},{'nhpulse.segmentation'});
                scalp = requireArtifact(context, {'printable-scalp'}, {'nhpulse.scalpModel'});
                exclusions = optionalArtifact(context, {'anatomical-exclusions'}, {'nhpulse.exclusion'});
                implants = [];
                if design.includeImplants
                    implants = optionalArtifacts(context, {'implant-keepout'}, {'nhpulse.exclusion'});
                end
                inputs = struct('anatomy',anatomy,'segmentation',segmentation, ...
                    'scalp',scalp,'anatomicalExclusion',exclusions,'implantExclusions',{implants});
                config=stageConfig('combined'); config.nElectrodes=config.nEeg;
                if isfield(config,'eegPlacementMode') && ~strcmp(config.eegPlacementMode,'uniform')
                    inputs.fiducials=optionalArtifact(context,{'model-fiducials'},{'nhpulse.fiducials'});
                end
                nhpulseServiceBuildEegLayout(context,inputs,config);
            case 'retention'
                layout = requireArtifact(context, {'combined-layout'}, ...
                    {'nhpulse.combinedLayout'});
                scalp = requireArtifact(context, {'printable-scalp'}, ...
                    {'nhpulse.scalpModel'});
                exclusion = optionalArtifact(context, ...
                    {'anatomical-exclusions'}, {'nhpulse.exclusion'});
                implants = [];
                if design.includeImplants
                    implants = optionalArtifacts(context, {'implant-keepout'}, ...
                        {'nhpulse.exclusion'});
                end
                inputs = struct('layout', layout, 'scalp', scalp, ...
                    'anatomicalExclusion', exclusion, ...
                    'implantExclusions', {implants});
                nhpulseServicePlanRetention(context, inputs, ...
                    stageConfig('retention'));
            case 'manufacturingInspector'
                design = inspectableArtifact(context, {'manufacturing-design'}, ...
                    {'nhpulse.manufacturingGeometry'});
                if ~strcmp(design.status, 'current') && strcmp(fig.Visible, 'on')
                    answer = uiconfirm(fig, sprintf([ ...
                        'This saved manufacturing design is %s because one or ', ...
                        'more upstream artifacts changed.\n\nInspection is safe, ', ...
                        'but the geometry should not be treated as the current ', ...
                        'design for this run.'], design.status), ...
                        'Inspect historical geometry?', ...
                        'Options', {'Inspect', 'Cancel'}, ...
                        'DefaultOption', 1, 'CancelOption', 2);
                    if ~strcmp(answer, 'Inspect'), return; end
                end
                acsInspectCapMakerManufacturingGeometry(design.path, ...
                    'showFigures', true, 'saveFigures', false);
            otherwise
                error('nhpulseApp:UnknownAction', ...
                    'Unknown workflow action: %s', action);
        end
    end

    function inputs = placementInputs(context,includeAnatomy)
        scalp=requireArtifact(context,{'printable-scalp'},{'nhpulse.scalpModel'});
        exclusion=optionalArtifact(context,{'anatomical-exclusions'},{'nhpulse.exclusion'});
        implants={}; design=designConfig();
        if design.includeImplants
            implants=optionalArtifacts(context,{'implant-keepout'},{'nhpulse.exclusion'});
        end
        inputs=struct('scalp',scalp,'anatomicalExclusion',exclusion,'implantExclusions',{implants});
        if includeAnatomy
            inputs.anatomy=requireArtifact(context,{'anatomy'},{'nhpulse.anatomy'});
            inputs.segmentation=electricalSegmentation(context);
        end
    end

    function segmentation=electricalSegmentation(context)
        design=designConfig(); keys={'segmentation'};
        if design.usePhoneScan, keys={'model-segmentation'}; end
        segmentation=requireArtifact(context,keys,{'nhpulse.segmentation'});
        metadata=segmentation.artifact.metadata;
        if design.usePhoneScan && isfield(metadata,'includeImplants') && metadata.includeImplants~=design.includeImplants
            error('nhpulseApp:ElectricalGeometrySettingsChanged', ...
                'Implant settings changed. Rebuild Warped electrical geometry before generating layouts or solving.');
        end
    end

    function onViewSavedStage(~,~)
        previousFigures=findall(groot,'Type','figure');
        context=selectedContext();
        qcVisibility=nhpulseDeferQcFigures();
        try
            item=workflow(selectedWorkflowIndex());
            if strcmp(item.key,'manufacturing')
                launchAction('manufacturingInspector');
            elseif strcmp(item.key,'target')
                artifact=inspectableArtifact(context,{'stimulation-target'},{'nhpulse.target'});
                nhpulseInspectStimulationTarget(artifact.path);
            else
                artifact=inspectableArtifact(context,{'fit-check-stl'},{'nhpulse.fitCheck'});
                replayFitCheck(artifact.path);
            end
        catch ME
            if strcmp(fig.Visible,'on'), uialert(fig,ME.message,'Inspection failed');
            else
                clear qcVisibility;
                rethrow(ME);
            end
        end
        collectResults(previousFigures,'Saved result inspection');
        clear qcVisibility;
        nhpulseRestoreAppFocus(fig,previousFigures);
    end

    function handle = requireArtifact(context, keys, types)
        handle = findArtifact(context, keys, types, true, true);
    end

    function handle = inspectableArtifact(context, keys, types)
        handle = findArtifact(context, keys, types, true, false);
    end

    function handle = optionalArtifact(context, keys, types)
        handle = findArtifact(context, keys, types, false, true);
    end

    function handles = optionalArtifacts(context, keys, types)
        state = fig.UserData;
        mask = strcmp({state.project.artifacts.runId}, context.runId) & ...
            pathMask({state.project.artifacts.manifestFile}, ...
            context.manifestFile) & ...
            strcmp({state.project.artifacts.status}, 'current');
        candidates = state.project.artifacts(mask);
        keep = ismember({candidates.artifactId}, keys) & ...
            ismember({candidates.type}, types);
        candidates = candidates(keep);
        handles = cell(numel(candidates), 1);
        for j = 1:numel(candidates)
            handles{j} = nhpulseResolveArtifact(context, ...
                candidates(j).artifactId, 'expectedType', types);
        end
    end

    function handle = findArtifact(context, keys, types, required, requireCurrent)
        state = fig.UserData;
        mask = strcmp({state.project.artifacts.runId}, context.runId) & ...
            pathMask({state.project.artifacts.manifestFile}, ...
            context.manifestFile);
        if requireCurrent
            mask = mask & strcmp({state.project.artifacts.status}, 'current');
        end
        candidates = state.project.artifacts(mask);
        idx = [];
        run=selectedRun(); records=run.manifest.artifacts;
        for j = 1:numel(keys)
            matches=strcmp({candidates.artifactId},keys{j});
            for k=1:numel(candidates)
                r=find(strcmp({records.artifactId},candidates(k).artifactId),1);
                if ~isempty(r) && isfield(records(r).metadata,'artifactKey')
                    matches(k)=matches(k)||strcmp(records(r).metadata.artifactKey,keys{j});
                end
            end
            idx=find(matches & ismember({candidates.type},types),1,'last');
            if ~isempty(idx), break; end
        end
        if isempty(idx) && isempty(keys)
            idx = find(ismember({candidates.type}, types), 1, 'last');
        end
        if isempty(idx)
            if required
                error('nhpulseApp:RequiredArtifactMissing', ...
                    'This stage requires a current %s artifact (%s). Complete or rerun its upstream stage first.', ...
                    strjoin(types, ' or '),strjoin(keys,', '));
            end
            handle = [];
            return;
        end
        handle = nhpulseResolveArtifact(context, candidates(idx).artifactId, ...
            'expectedType', types, 'requireCurrent', requireCurrent, ...
            'verifyContent', false);
    end

    function onInspectArtifact(~, ~)
        previousFigures=findall(groot,'Type','figure');
        artifact = selectedArtifact();
        if isempty(artifact), return; end
        qcVisibility=nhpulseDeferQcFigures();
        setBusy(true, ['Opening ' artifact.label '...']);
        cleanup = onCleanup(@() setBusy(false, 'Ready'));
        try
            switch artifact.type
                case 'nhpulse.target'
                    nhpulseInspectStimulationTarget(artifact.path);
                case 'nhpulse.fitCheck'
                    replayFitCheck(artifact.path);
                case 'nhpulse.scalpModel'
                    acsInspectCapMakerSkinMesh(artifact.path, ...
                        'showFigures', true, 'verbose', true);
                case 'nhpulse.manufacturingGeometry'
                    acsInspectCapMakerManufacturingGeometry(artifact.path, ...
                        'showFigures', true, 'saveFigures', false);
                case 'nhpulse.wireRoutingPlan'
                    acsInspectEegWireRouting(artifact.path);
                case {'nhpulse.optimizedMontage', 'nhpulse.combinedLayout', ...
                        'nhpulse.stimulationProtocol'}
                    reviewArgs = {'showParameterFigure', true, 'verbose', true};
                    if artifact.registered
                        reviewArgs = [reviewArgs, ...
                            {'projectContext', selectedContext()}]; %#ok<AGROW>
                    end
                    if selectedRunUsesDummyLeadField()
                        reviewArgs = [reviewArgs, {'showField', 'never', ...
                            'showEegTopography', 'never'}]; %#ok<AGROW>
                        setStatus(['Dummy lead-field run: showing the current ', ...
                            'recipe only; physical field replay is disabled.']);
                    end
                    acsShowTesStimulationParameters(artifact.path, reviewArgs{:});
                otherwise
                    error('nhpulseApp:NoInspector', ...
                        'No specialized inspector is registered for %s.', ...
                        artifact.type);
            end
        catch ME
            if strcmp(fig.Visible, 'on')
                uialert(fig, ME.message, 'Inspection failed');
            else
                clear qcVisibility;
                rethrow(ME);
            end
        end
        clear cleanup
        collectResults(previousFigures,artifact.label);
        clear qcVisibility;
        nhpulseRestoreAppFocus(fig,previousFigures);
    end

    function collectResults(previousFigures,stageName)
        metadata=struct('stage',stageName,'runId','','subjectId','');
        run=selectedRun();
        if ~isempty(run)
            metadata.runId=run.runId;
            metadata.subjectId=runSubject(run);
        end
        try
            captured=results.CaptureNewFigures(previousFigures,metadata);
        catch ME
            warning('nhpulseApp:ResultsKeptSeparate', ...
                'QC windows were left separate because collection failed: %s',ME.message);
            return;
        end
        if captured.captured>0, workspaceTabs.SelectedTab=resultsTab; end
        for i=1:numel(captured.messages)
            warning('nhpulseApp:ResultsKeptSeparate','%s',captured.messages{i});
        end
    end

    function tf = selectedRunUsesDummyLeadField()
        tf = false;
        run = selectedRun();
        if isempty(run) || ~isfield(run.manifest, 'artifacts'), return; end
        artifacts = run.manifest.artifacts;
        for j = 1:numel(artifacts)
            metadata = artifacts(j).metadata;
            if ~isstruct(metadata), continue; end
            key = artifacts(j).artifactId;
            if isfield(metadata, 'artifactKey')
                key = char(metadata.artifactKey);
            end
            if ~any(strcmp(key, {'final-lead-field', 'optimized-montage'}))
                continue;
            end
            mode = '';
            if isfield(metadata, 'leadFieldMode')
                mode = char(metadata.leadFieldMode);
            elseif isfield(metadata, 'mode')
                mode = char(metadata.mode);
            end
            if any(strcmpi(strtrim(mode), ...
                    {'dummy', 'synthetic', 'developmentheuristic'}))
                tf = true;
                return;
            end
        end
    end

    function artifact = selectedArtifact()
        state = fig.UserData;
        artifact = [];
        row = state.selectedArtifactRow;
        if ~isempty(row) && row >= 1 && row <= numel(state.artifactRows)
            artifact = state.artifactRows(row);
        end
    end

    function onOpenProjectFolder(~, ~)
        openFolder(projectField.Value);
    end

    function onOpenArtifactFolder(~, ~)
        artifact = selectedArtifact();
        if isempty(artifact), return; end
        openFolder(fileparts(artifact.path));
    end

    function onImportLegacy(~, ~)
        state = fig.UserData;
        legacy = filteredLegacyArtifacts();
        if isempty(legacy), return; end
        subjects = unique(arrayfun(@legacySubject, legacy, ...
            'UniformOutput', false), 'stable');
        subjects = subjects(~strcmp(subjects, 'Unspecified'));
        if strcmp(subjectDropDown.Value, 'All subjects') && numel(subjects) > 1
            message = ['Select one subject before importing so files from ', ...
                'different subjects are not combined into one run.'];
            if strcmp(fig.Visible, 'on')
                uialert(fig, message, 'Select a subject');
                return;
            end
            error('nhpulseApp:LegacySubjectAmbiguous', message);
        end
        if strcmp(subjectDropDown.Value, 'All subjects')
            if isempty(subjects), subject = 'Unspecified'; else, subject = subjects{1}; end
        else
            subject = subjectDropDown.Value;
        end
        if strcmp(fig.Visible, 'on')
            answer = uiconfirm(fig, sprintf([ ...
                'Register %d existing artifact(s) for %s?\n\n', ...
                'Files will not be moved or modified. Parent relationships ', ...
                'will remain explicitly unknown.'], numel(legacy), subject), ...
                'Import existing outputs', ...
                'Options', {'Import', 'Cancel'}, ...
                'DefaultOption', 1, 'CancelOption', 2);
            if ~strcmp(answer, 'Import'), return; end
        end
        setBusy(true, 'Registering existing outputs...');
        cleanup = onCleanup(@() setBusy(false, 'Ready'));
        try
            nhpulseImportLegacyArtifacts(state.project, ...
                'selection', {legacy.path}, 'dryRun', false, ...
                'runLabel', [subject ' imported outputs'], ...
                'metadata', struct('subjectId', subject), 'verbose', true);
            refreshProject(false);
        catch ME
            if strcmp(fig.Visible, 'on')
                uialert(fig, ME.message, 'Import failed');
            else
                rethrow(ME);
            end
        end
        clear cleanup
    end

    function legacy = filteredLegacyArtifacts()
        state = fig.UserData;
        legacy = state.project.legacyArtifacts;
        if strcmp(subjectDropDown.Value, 'All subjects') || isempty(legacy)
            return;
        end
        keep = false(numel(legacy), 1);
        for i = 1:numel(legacy)
            keep(i) = strcmp(legacySubject(legacy(i)), subjectDropDown.Value);
        end
        legacy = legacy(keep);
    end

    function clearProjectDisplay()
        state = fig.UserData;
        state.project = [];
        state.runMap = zeros(0, 1);
        state.artifactRows = repmat(emptyArtifact(), 0, 1);
        state.selectedArtifactRow = [];
        fig.UserData = state;
        subjectDropDown.ItemsData={};
        subjectDropDown.Items = {'All subjects'};
        subjectDropDown.Value = 'All subjects';
        runDropDown.Items = {'No registered runs'};
        runDropDown.Value = 'No registered runs';
        runDropDown.Enable = 'off';
        artifactTable.Data = emptyArtifactTable();
        summaryLabel.Text = 'Project unavailable.';
        launchButton.Enable = 'off';
        settingsButton.Enable = 'off';
        inspectButton.Enable = 'off';
        artifactFolderButton.Enable = 'off';
        importButton.Enable = 'off';
        newRunButton.Enable = 'off';
    end

    function beginOperation(stage,configuration,context)
        if nargin<3, context=selectedContext(); end
        if ~isempty(activeOperation)
            error('nhpulseApp:OperationRunning','Wait for the current operation to finish.');
        end
        workspaceTabs.SelectedTab=activityTab;
        activeOperation=nhpulseOperation(context,stage,configuration,@onOperationUpdate);
        operationTimer=timer('ExecutionMode','fixedSpacing','Period',1,'BusyMode','drop', ...
            'TimerFcn',@(~,~) updateOperationClock());
        start(operationTimer);
        drawnow;
    end

    function updateOperationClock()
        if isempty(activeOperation) || ~isgraphics(fig), return; end
        record=activeOperation.GetState();
        activity.ElapsedLabel.Text=sprintf('Elapsed: %.0f s',record.elapsedSeconds);
    end

    function onOperationUpdate(record)
        if ~isgraphics(fig), return; end
        activity.Update(record);
        state=fig.UserData; state.operation=record; fig.UserData=state;
        setStatus(sprintf('%s | %.0f s | %s',record.stage,record.elapsedSeconds,record.phase));
    end

    function onCancelOperation(~,~)
        if ~isempty(activeOperation), activeOperation.RequestCancel(); end
    end

    function record=finishOperation(status,exception)
        record=[];
        if nargin<2, exception=[]; end
        if isempty(activeOperation), return; end
        activeOperation.Finish(status,exception);
        record=activeOperation.GetState();
        activeOperation=[];
        if ~isempty(operationTimer) && isvalid(operationTimer)
            stop(operationTimer); delete(operationTimer);
        end
        operationTimer=[];
    end

    function setBusy(tf, message)
        if ~isgraphics(fig), return; end
        if ~tf && ~isempty(activeOperation), tf=true; end
        controls = {newProjectButton,newRunButton,browseButton, openButton, refreshButton, folderButton, ...
            subjectDropDown, runDropDown, workflowList, launchButton, ...
            settingsButton, viewStageButton, inspectButton, artifactFolderButton, importButton};
        if tf
            fig.Pointer = 'watch';
            for i = 1:numel(controls), controls{i}.Enable = 'off'; end
        else
            fig.Pointer = 'arrow';
            refreshButton.Enable = 'on';
            newProjectButton.Enable = 'on';
            browseButton.Enable = 'on';
            openButton.Enable = 'on';
            folderButton.Enable = 'on';
            if ~isempty(fig.UserData.project)
                subjectDropDown.Enable = 'on';
                workflowList.Enable = 'on';
                if ~isempty(fig.UserData.runMap), runDropDown.Enable = 'on'; end
                updateWorkflowSelection();
                artifact = selectedArtifact();
                if ~isempty(artifact)
                    inspectButton.Enable = onOff(canInspect(artifact.type));
                    artifactFolderButton.Enable = 'on';
                end
                importButton.Enable = onOff(isLegacySelection() && ...
                    ~isempty(filteredLegacyArtifacts()));
            end
        end
        if ~isempty(message), setStatus(message); end
        drawnow limitrate;
    end

    function setStatus(message)
        if isgraphics(statusLabel), statusLabel.Text = message; end
    end

    function restoreWorkflowSelection(selection)
        index = 1;
        if isfield(selection,'workflowKey')
            found = find(strcmp({workflow.key},selection.workflowKey),1);
            if ~isempty(found), index=found; end
        end
        workflowList.Value = workflowList.Items{index};
        updateWorkflowSelection();
    end

    function state=stashRunSettings(state)
        if isempty(state.settingsRunId), return; end
        presets=struct();
        names=fieldnames(state.stageSettingInfo);
        for i=1:numel(names), presets.(names{i})=state.stageSettingInfo.(names{i}).preset; end
        configs=state.stageConfigs;
        if isfield(configs,'design') && isfield(configs.design,'confirmStageLaunches')
            configs.design=rmfield(configs.design,'confirmStageLaunches');
        end
        entry=struct('runId',state.settingsRunId,'manifestFile',state.settingsManifestFile, ...
            'stageConfigs',configs,'stagePresets',presets);
        index=findRunSettings(state.runSettings,entry.runId,entry.manifestFile);
        if isempty(index), state.runSettings(end+1)=entry;
        else, state.runSettings(index)=entry; end
    end

    function syncRunSettings()
        state=stashRunSettings(fig.UserData);
        run=selectedRun();
        id=''; manifest='';
        if ~isempty(run)
            id=run.runId; manifest=relativeManifestPath(run.manifestFile,state.project.projectRoot);
        end
        if strcmp(state.settingsRunId,id) && strcmp(state.settingsManifestFile,manifest)
            fig.UserData=state; return;
        end
        state.stageConfigs=struct(); state.stageSettingInfo=struct();
        state.settingsRunId=id; state.settingsManifestFile=manifest;
        if ~isempty(id)
            index=findRunSettings(state.runSettings,id,manifest);
            if ~isempty(index)
                saved=state.runSettings(index);
                [state.stageConfigs,state.stageSettingInfo]=restoreStageConfigs(saved);
            elseif ~isempty(fieldnames(state.legacySettings))
                [state.stageConfigs,state.stageSettingInfo]=restoreStageConfigs(state.legacySettings);
                state.legacySettings=struct();
            end
            if ~isfield(state.stageConfigs,'design') && isfield(run.manifest.metadata,'usePhoneScan')
                [state.stageConfigs.design,state.stageSettingInfo.design]=nhpulseResolveStageSettings('design', ...
                    'overrides',struct('usePhoneScan',run.manifest.metadata.usePhoneScan));
            end
            if isfield(run.manifest.metadata,'workflow') && strcmp(run.manifest.metadata.workflow,'realSubjectApplication')
                if ~isfield(state.stageConfigs,'modeling')
                    [state.stageConfigs.modeling,state.stageSettingInfo.modeling]=nhpulseResolveStageSettings('modeling', ...
                        'overrides',struct('mode','roast','activeElectrodeCount',8));
                end
                if ~isfield(state.stageConfigs,'fiducials')
                    [state.stageConfigs.fiducials,state.stageSettingInfo.fiducials]=nhpulseResolveStageSettings('fiducials', ...
                        'overrides',struct('fiducialLabels',{{'Nas','Lpa','Rpa','Loc','Roc','Ini'}}));
                end
            end
        end
        if isfield(state.stageConfigs,'design')
            state.stageConfigs.design.confirmStageLaunches=state.preferences.confirmStageLaunches;
        end
        fig.UserData=state;
        if isempty(activeOperation)
            activity.Reset();
        end
        if isempty(activeOperation) && ~isempty(run)
            previous=nhpulseLastOperation(selectedContext());
            if ~isempty(previous)
                if strcmp(previous.status,'running')
                    previous.status='incomplete';
                    previous.phase='No completion recorded: this operation may be interrupted or running elsewhere. Verify outputs before rerunning.';
                end
                activity.Update(previous);
            end
        end
    end

    function index=findRunSettings(entries,id,manifest)
        index=[];
        for i=1:numel(entries)
            if strcmp(entries(i).runId,id) && ...
                    strcmp(strrep(entries(i).manifestFile,'\','/'),strrep(manifest,'\','/'))
                index=i; return;
            end
        end
    end

    function name=relativeManifestPath(name,projectRoot)
        prefix=[projectRoot filesep];
        if startsWith(name,prefix,'IgnoreCase',ispc), name=name(numel(prefix)+1:end); end
    end

    function [configs,infos] = restoreStageConfigs(saved)
        configs = struct();
        infos = struct();
        for i=1:numel(workflow)
            key = workflow(i).key;
            field = matlab.lang.makeValidName(key);
            if ~hasStageSettings(key) || ~isfield(saved.stageConfigs,field)
                continue;
            end
            try
                definition = nhpulseStageSettings(key);
                preset = definition.defaultPreset;
                if isfield(saved.stagePresets,field)
                    preset = saved.stagePresets.(field);
                end
                [configs.(field),infos.(field)] = nhpulseResolveStageSettings(key, ...
                    'preset',preset,'overrides',saved.stageConfigs.(field));
            catch settingsError
                warning('nhpulseApp:SettingsRestoreFailed', ...
                    'Using defaults for %s: %s',key,settingsError.message);
            end
        end
    end

    function saveSession()
        state = fig.UserData;
        state=stashRunSettings(state);
        fig.UserData=state;
        if ~opts.persistSession || isempty(state.project) || ~state.sessionSaveAllowed
            return;
        end
        selection = captureProjectSelection();
        prefix = [state.project.projectRoot filesep];
        if startsWith(selection.manifestFile,prefix,'IgnoreCase',ispc)
            selection.manifestFile = selection.manifestFile(numel(prefix)+1:end);
        end
        presets = struct();
        fields = fieldnames(state.stageSettingInfo);
        for i=1:numel(fields)
            presets.(fields{i}) = state.stageSettingInfo.(fields{i}).preset;
        end
        saved = struct('selection',selection,'stageConfigs',state.stageConfigs, ...
            'stagePresets',presets,'runSettings',state.runSettings, ...
            'preferences',state.preferences,'legacySettings',state.legacySettings);
        try
            nhpulseAppSession('save',state.project.projectRoot,saved);
        catch sessionError
            warning('nhpulseApp:SessionSaveFailed','%s',sessionError.message);
            setStatus(['Session could not be saved: ' sessionError.message]);
        end
    end

    function onClose(~, ~)
        if ~isempty(activeOperation)
            if strcmp(fig.Visible,'on')
                choice=uiconfirm(fig, ...
                    'An operation is running. Request cancellation at its next safe checkpoint and keep the app open?', ...
                    'Operation running','Options',{'Request cancellation','Keep running'}, ...
                    'DefaultOption',2,'CancelOption',2);
                if strcmp(choice,'Request cancellation'), activeOperation.RequestCancel(); end
            else
                activeOperation.RequestCancel();
            end
            return;
        end
        saveSession();
        delete(fig);
    end
end

function tf = hasStageSettings(stageKey)
    tf = false;
    try
        nhpulseStageSettings(stageKey);
        tf = true;
    catch ME
        if ~strcmp(ME.identifier, 'nhpulseStageSettings:UnknownStage')
            rethrow(ME);
        end
    end
end

function tf = isCancellationError(exception)
    tf = contains(lower(char(exception.identifier)), 'cancel');
    if tf, return; end
    for i = 1:numel(exception.cause)
        if isCancellationError(exception.cause{i})
            tf = true;
            return;
        end
    end
end

function message = friendlyLaunchError(exception, item)
    message = exception.message;
    if strcmp(exception.identifier, 'nhpulseResolveArtifact:ArtifactNotCurrent') || ...
            contains(lower(exception.message), 'parent is stale') || ...
            contains(lower(exception.message), 'upstream parent')
        if item.modifiesArtifacts
            message = sprintf(['%s\n\nThis stage creates or replaces artifacts, so ', ...
                'all of its inputs must be current. Repair or rerun the first ', ...
                'stale upstream stage, then continue forward. Existing saved ', ...
                'products can still be inspected from the Artifacts table.'], ...
                exception.message);
        else
            message = sprintf(['%s\n\nThe saved product may still be inspected, ', ...
                'but it should not be used as a current pipeline input.'], ...
                exception.message);
        end
    end
end

function [projectRoot, opts] = parseInputs(varargin)
    projectRoot = defaultProjectRoot();
    if ~isempty(varargin) && (ischar(varargin{1}) || isstring(varargin{1})) && ...
            ~any(strcmpi(char(varargin{1}), ...
            {'projectRoot', 'verifyContent', 'discoverLegacy', 'visible', 'persistSession'}))
        projectRoot = char(varargin{1});
        varargin(1) = [];
    end
    p = inputParser;
    addParameter(p, 'projectRoot', projectRoot, @(x) ischar(x) || isstring(x));
    addParameter(p, 'verifyContent', false, @isBoolLike);
    addParameter(p, 'discoverLegacy', 'auto', ...
        @(x) ischar(x) || isstring(x));
    addParameter(p, 'visible', 'on', @(x) any(strcmpi(char(x), {'on', 'off'})));
    addParameter(p, 'persistSession', true, @isBoolLike);
    parse(p, varargin{:});
    projectRoot = char(p.Results.projectRoot);
    opts = p.Results;
    opts.verifyContent = logical(opts.verifyContent);
    opts.discoverLegacy = validatestring(lower(char(opts.discoverLegacy)), ...
        {'auto', 'always', 'never'}, mfilename, 'discoverLegacy');
    opts.visible = lower(char(opts.visible));
    opts.persistSession = logical(opts.persistSession);
end

function projectRoot = defaultProjectRoot()
    projectRoot = pwd;
    if exist('acsPaths', 'file') ~= 2
        return;
    end
    try
        P = acsPaths();
        if isfield(P, 'outputRoot') && ~isempty(P.outputRoot) && ...
                exist(P.outputRoot, 'dir') == 7
            projectRoot = char(P.outputRoot);
        end
    catch
    end
end

function workflow = workflowDefinitions()
    workflow = repmat(struct('key', '', 'name', '', 'description', '', ...
        'artifactKeys', {{}}, 'outputTypes', {{}}, 'action', '', ...
        'buttonLabel', '', 'modifiesArtifacts', false, ...
        'confirmation', ''), 0, 1);
    workflow(end + 1) = stage('design', 'Design choices', ...
        'Choose combined tES/EEG or EEG-only, and whether this cap includes implants. Settings are saved per project.', ...
        {}, {});
    workflow(end + 1) = stage('inputs', 'Inputs', ...
        'Register the anatomical image and tissue segmentation used by this run.', ...
        {'anatomy', 'segmentation'}, {'nhpulse.anatomy', 'nhpulse.segmentation'});
    workflow(end + 1) = stageAction('scalp', 'Scalp model', ...
        'Build the canonical full-head scalp shared by modeling and cap design.', ...
        {'full-head-scalp'}, {'nhpulse.scalpModel'},'buildScalp','Build scalp model');
    workflow(end + 1) = stageAction('fiducials', 'Fiducials', ...
        'Select matching anatomical landmarks on the full-head MRI scalp. Leave absent landmarks unselected; the scan registration uses common labels.', ...
        {'model-fiducials'}, {'nhpulse.fiducials'},'fiducials','Open fiducial picker');
    workflow(end + 1) = stageAction('phoneCrop','Phone scan crop', ...
        'Retain the head from the millimeter-scale phone scan. For an already cropped PLY, disable Edit crop box in Settings.', ...
        {'phone-head'},{'nhpulse.phoneScan'},'phoneCrop','Prepare phone scan');
    workflow(end + 1) = stageAction('phoneFiducials','Phone scan fiducials', ...
        'Pick the same named landmarks as on the MRI scalp. At least three non-collinear common landmarks are needed; the septum is not required.', ...
        {'phone-fiducials'},{'nhpulse.fiducials'},'phoneFiducials','Pick scan landmarks');
    workflow(end + 1) = stageAction('phoneRegistration','Phone scan registration', ...
        'Rigidly align the phone scan to the MRI scalp without changing scale. Inspect the overlay before warping; revise landmarks if needed.', ...
        {'phone-registration'},{'nhpulse.registration'},'phoneRegistration','Register phone scan');
    workflow(end + 1) = stageAction('phoneObject','Phone implant exclusion (optional)', ...
        'Mark visible implant vertices in the registered scan so they do not pull the scalp outward. Skip if the scan contains no implant.', ...
        {'phone-object'},{'nhpulse.implantTrace'},'phoneObject','Mark scan implant');
    workflow(end + 1) = stageAction('phoneWarp','Phone scalp warp', ...
        'Fit the MRI scalp to the registered scan at a broad spatial scale, then apply automatic dent repair and smoothing. The phone scan is not deformed.', ...
        {'warped-scalp'},{'nhpulse.scalpModel'},'phoneWarp','Warp scalp to scan');
    workflow(end + 1) = stageAction('crop', 'Printable crop', ...
        'Choose the scalp footprint and printer-bed plane for the cap.', ...
        {'crop-plane', 'printable-scalp'}, ...
        {'nhpulse.cropPlane', 'nhpulse.scalpModel'}, 'crop', 'Open crop tool');
    workflow(end + 1) = stageAction('exclusions', 'Anatomical exclusions', ...
        'Mark ears, face, and other scalp regions that must not receive cap material.', ...
        {'anatomical-exclusions'}, {'nhpulse.exclusion'}, ...
        'exclusions', 'Open exclusion tool');
    workflow(end + 1) = stageAction('target', 'Stimulation target', ...
        'Select the brain location used by montage optimization.', ...
        {'stimulation-target'}, {'nhpulse.target'}, ...
        'target', 'Open target picker');
    workflow(end + 1) = stageAction('implant', 'Implants', ...
        'Place the headpost or implant model and derive its cap keepout.', ...
        {'implant-placement', 'implant-keepout'}, ...
        {'nhpulse.implantPlacement', 'nhpulse.exclusion'}, ...
        'headpost', 'Open headpost planner');
    workflow(end + 1) = stageAction('fitcheck', 'PLA fit check', ...
        'Build a sparse, quick-print scaffold for checking gross scalp fit.', ...
        {'fit-check-stl'}, {'nhpulse.fitCheck'},'fitcheck','Generate PLA fit check');
    workflow(end + 1) = stageAction('electricalGeometry','Warped electrical geometry', ...
        'Build tissue labels from the shared warped full-head scalp and, when enabled, the placed solid titanium headpost. Complete this before generating tES candidates or solving.', ...
        {'model-segmentation'},{'nhpulse.segmentation'},'electricalGeometry','Build electrical labels');
    workflow(end + 1) = stageAction('layout', 'Candidate layout', ...
        'Place the starting candidate tES electrode locations. Optional iterative growth follows the initial solve.', ...
        {'candidate-layout'}, {'nhpulse.candidateLayout'},'candidateLayout','Generate candidate layout');
    workflow(end + 1) = stageAction('modeling', 'Lead field and optimization', ...
        'Generate electrical lead fields and optimize currents/active contacts on the current candidate layout. Use the optional growth stage to add candidates and reoptimize.', ...
        {'final-lead-field', 'optimized-montage'}, ...
        {'nhpulse.leadField', 'nhpulse.optimizedMontage'},'modeling','Solve and optimize currents');
    workflow(end).confirmation=['Real-subject ROAST lead fields can take many minutes per channel and hours per montage. ', ...
        'Cancellation waits for the current external solver call to return. Dummy mode is only a fast plumbing check.'];
    workflow(end + 1) = stageAction('growth', 'Iterative candidate growth (optional)', ...
        'Add candidate sites using surrogate targeting utility and exploration, solve the expanded layouts, and optimize currents after each round. Skip this stage to keep the fixed-candidate result. Uses Modeling settings; matching checkpoints resume with Recompute off.', ...
        {'candidate-growth'}, {'nhpulse.growthRun'},'candidateGrowth','Grow candidates and reoptimize');
    workflow(end).confirmation=['Each growth round can require a new solve for the entire enlarged montage, not just the added electrodes. ', ...
        'Real-subject ROAST growth may take hours. Cancellation waits for the current external solver call.'];
    workflow(end + 1) = stageAction('combined', 'Final electrode layout', ...
        'For EEG-only caps, build recording sites directly on the scalp without a target or tES solve. Combined designs use the optimized montage.', ...
        {'combined-layout'}, {'nhpulse.combinedLayout'}, 'finalLayout', 'Build final layout');
    workflow(end + 1) = stageAction('retention', 'Velcro retention', ...
        'Optionally place and refine six attachment loops for external straps. Manufacturing can also proceed without a retention plan.', ...
        {'retention-plan'}, {'nhpulse.retentionPlan'}, ...
        'retention', 'Open anchor planner');
    item = stageAction('manufacturing', 'Manufacturing', ...
        'Inspect the assembled cap geometry and final dual-material STL products.', ...
        {'manufacturing-design', 'tpe-stl', 'pla-stl'}, ...
        {'nhpulse.manufacturingGeometry', 'nhpulse.manufacturingStl'}, ...
        'buildManufacturing', 'Generate cap STLs');
    workflow(end + 1) = item;
end

function value = stage(key, name, description, artifactKeys, outputTypes)
    value = struct('key', key, 'name', name, 'description', description, ...
        'artifactKeys', {artifactKeys}, 'outputTypes', {outputTypes}, ...
        'action', '', 'buttonLabel', 'No interactive tool', ...
        'modifiesArtifacts', false, 'confirmation', '');
end

function value = stageAction(key, name, description, artifactKeys, ...
        outputTypes, action, buttonLabel)
    value = stage(key, name, description, artifactKeys, outputTypes);
    value.action = action;
    value.buttonLabel = buttonLabel;
    value.modifiesArtifacts = true;
    value.confirmation = ['This opens the existing specialized tool and ', ...
        'records its accepted output in the selected run.'];
end

function status = stageStatus(run, project, definition)
    if isempty(run)
        status = 'No run';
        return;
    end
    mask = strcmp({project.artifacts.runId}, run.runId) & ...
        pathMask({project.artifacts.manifestFile},run.manifestFile);
    artifacts = project.artifacts(mask);
    matched = false(1, numel(artifacts));
    for i = 1:numel(definition.artifactKeys)
        matched = matched | strcmp({artifacts.artifactId}, ...
            definition.artifactKeys{i});
        for k=1:numel(artifacts)
            records=run.manifest.artifacts;
            r=find(strcmp({records.artifactId},artifacts(k).artifactId),1);
            if ~isempty(r) && isfield(records(r).metadata,'artifactKey')
                matched(k)=matched(k)||strcmp(records(r).metadata.artifactKey,definition.artifactKeys{i});
            end
        end
    end
    if isempty(definition.artifactKeys)
        matched = ismember({artifacts.type}, definition.outputTypes);
    end
    artifacts = artifacts(matched);
    if isempty(artifacts)
        status = 'Not started';
        return;
    end
    values = {artifacts.status};
    if all(strcmp(values, 'current')) && ...
            numel(unique({artifacts.artifactId})) >= ...
            max(1, numel(definition.artifactKeys))
        status = 'Current';
    elseif any(strcmp(values, 'stale'))
        status = 'Stale';
    elseif any(strcmp(values, 'missing'))
        status = 'Missing';
    elseif any(strcmp(values, 'incompatible'))
        status = 'Incompatible';
    else
        status = 'Partial';
    end
end

function status = legacyStageStatus(legacy, definition)
    if isempty(legacy)
        status = 'Not started';
        return;
    end
    matched = ismember({legacy.type}, definition.outputTypes);
    if any(matched)
        status = 'Unregistered';
    else
        status = 'Not started';
    end
end

function rows = legacyRows(legacy)
    rows = repmat(emptyArtifact(), numel(legacy), 1);
    for i = 1:numel(legacy)
        rows(i).source = 'legacy';
        rows(i).artifactId = legacy(i).discoveryId;
        rows(i).type = legacy(i).type;
        rows(i).label = legacy(i).label;
        rows(i).path = legacy(i).path;
        rows(i).stage = legacy(i).stage;
        rows(i).stageOrder = legacy(i).stageOrder;
        rows(i).status = 'unregistered';
        rows(i).registered = false;
        rows(i).messages = {legacy(i).reason};
    end
end

function subject = legacySubject(item)
    subject = 'Unspecified';
    relativePath = strrep(char(item.relativePath), '\', '/');
    parts = strsplit(relativePath, '/');
    parts = parts(~cellfun(@isempty, parts));
    if numel(parts) < 2, return; end
    subjectsIndex = find(strcmpi(parts, 'subjects'), 1);
    if ~isempty(subjectsIndex) && subjectsIndex < numel(parts)
        subject = parts{subjectsIndex + 1};
        return;
    end
    syntheticIndex = find(strcmpi(parts, 'syntheticMwe'), 1);
    if ~isempty(syntheticIndex) && syntheticIndex < numel(parts)
        subject = parts{syntheticIndex + 1};
        return;
    end
    ignored = {'outputs', 'capMaker', 'segmentation', 'qc', 'manifests'};
    directoryParts = parts(1:(end - 1));
    normalized = cellfun(@lower, directoryParts, 'UniformOutput', false);
    idx = find(~ismember(normalized, ignored), 1);
    if ~isempty(idx), subject = directoryParts{idx}; end
end

function subject = runSubject(run)
    subject = 'Unspecified';
    metadata = run.manifest.metadata;
    if isstruct(metadata) && isfield(metadata, 'subjectId') && ...
            ~isempty(metadata.subjectId)
        subject = char(metadata.subjectId);
    end
end

function value = shortType(value)
    value = char(value);
    if startsWith(value, 'nhpulse.'), value = value(9:end); end
end

function mask = pathMask(paths, target)
    if ispc
        mask = strcmpi(paths, target);
    else
        mask = strcmp(paths, target);
    end
end

function tf = canInspect(type)
    tf = any(strcmp(type, {'nhpulse.target','nhpulse.scalpModel', 'nhpulse.fitCheck', ...
        'nhpulse.manufacturingGeometry', 'nhpulse.optimizedMontage', ...
        'nhpulse.combinedLayout', 'nhpulse.stimulationProtocol', 'nhpulse.wireRoutingPlan'}));
end

function tableValue = emptyArtifactTable()
    tableValue = cell2table(cell(0, 5), 'VariableNames', ...
        {'Stage', 'Type', 'Label', 'Status', 'Path'});
end

function value = emptyArtifact()
    value = struct('source', '', 'runId', '', 'manifestFile', '', ...
        'artifactId', '', 'type', '', 'label', '', 'path', '', ...
        'stage', '', 'stageOrder', 999, 'status', '', ...
        'registered', true, 'messages', {{}});
end

function value = centeredPosition(sizePx)
    screen = get(groot, 'ScreenSize');
    width = min(sizePx(1), max(900, screen(3) - 80));
    height = min(sizePx(2), max(620, screen(4) - 100));
    value = [max(20, screen(1) + (screen(3) - width) / 2), ...
        max(40, screen(2) + (screen(4) - height) / 2), width, height];
end

function openFolder(folder)
    if exist(folder, 'dir') ~= 7
        error('nhpulseApp:FolderMissing', 'Folder does not exist: %s', folder);
    end
    if ispc
        winopen(folder);
    elseif ismac
        system(sprintf('open "%s"', strrep(folder, '"', '\"')));
    else
        system(sprintf('xdg-open "%s" >/dev/null 2>&1 &', ...
            strrep(folder, '"', '\"')));
    end
end

function value = onOff(tf)
    if tf, value = 'on'; else, value = 'off'; end
end

function tf = isBoolLike(x)
    tf = (islogical(x) || isnumeric(x)) && isscalar(x);
end

function ensureApplicationPath()
    repoRoot=fileparts(mfilename('fullpath'));
    expected={fullfile(repoRoot,'acsUtilities','acsUiFigure.m'), ...
        fullfile(repoRoot,'capMaker','geometry','makeEdgeRails.m')};
    resolved={which('acsUiFigure'),which('makeEdgeRails')};
    if all(strcmpi(strrep(expected,'\','/'),strrep(resolved,'\','/'))), return; end
    try
        setNHPulsePath('repoRoot',repoRoot,'savePath',false,'verbose',false);
        if exist('acsUiFigure','file')~=2 || exist('makeEdgeRails','file')~=2
            error('nhpulseApp:MissingSupportFolders','NHPulse support folders are missing from this checkout.');
        end
    catch ME
        problem=MException('nhpulseApp:PathSetupFailed', ...
            ['NHPulse could not initialize its MATLAB path. From the top-level ', ...
             'NHPulse folder, run setNHPulsePath and retry nhpulseApp.\n', ...
             'Checkout: %s\nDetails: %s'],repoRoot,ME.message);
        problem=addCause(problem,ME);
        throwAsCaller(problem);
    end
end

function replayFitCheck(stlFile)
    [folder,stem,ext]=fileparts(stlFile);
    if strcmpi(ext,'.stl') && endsWith(stem,'_PLA')
        reportFile=fullfile(folder,[stem(1:end-4) '_report.mat']);
    else
        reportFile=stlFile;
    end
    acsReplayCapMakerFitCheck(reportFile,'saveFigures',false);
end

function label=nameForDisplay(root,kind,key,fallback)
    label=fallback;
    try
        alias=nhpulseDisplayNames('get',root,kind,key);
        if ~isempty(alias), label=alias; end
    catch
        % Presentation metadata must not prevent opening a scientific project.
    end
end
