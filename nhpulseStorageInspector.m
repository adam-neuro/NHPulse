function app=nhpulseStorageInspector(projectRoots,varargin)
% NHPULSESTORAGEINSPECTOR Dependency/storage explorer with explicit safe actions.
% Browsing never alters project files. Display names write presentation-only
% metadata; archive/backup makes a verified NEW copy without removing sources.
% Options: visible, inventoryFiles, verifyContent.
    repo=fileparts(mfilename('fullpath'));
    if exist('acsUiFigure','file')~=2
        addpath(repo); setNHPulsePath('repoRoot',repo,'savePath',false,'verbose',false);
    end
    if nargin<1 || isempty(projectRoots)
        projectRoots=uigetdir(pwd,'Select project/output folder to inspect');
        if isequal(projectRoots,0), app=[]; return; end
    end
    p=inputParser;
    addParameter(p,'visible','on',@(x) ischar(x)||isstring(x));
    addParameter(p,'inventoryFiles',true,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'verifyContent',false,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'openProjectFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    parse(p,varargin{:}); opts=p.Results;
    roots=cellstr(projectRoots); audit=[]; nodes={}; stopped=false; busy=false;
    quarantineLibrary=nhpulseCleanupInternal('defaultQuarantineRoot',roots);
    fig=acsUiFigure('Name','NHPulse Storage Inspector','Position',[80 80 1320 780], ...
        'Visible',char(opts.visible),'Tag','nhpulseStorageInspector');
    layout=uigridlayout(fig,[3 1]); layout.RowHeight={38,'1x',42}; layout.Padding=[10 8 10 8];
    toolbar=uigridlayout(layout,[1 8]); toolbar.Padding=[0 0 0 0];
    toolbar.ColumnWidth={'1x',36,60,86,110,126,70,36};
    pathField=uieditfield(toolbar,'Value',roots{1},'Tooltip','Project/output folder; Scan replaces the indexed library');
    browse=uibutton(toolbar,'Text','...','Tooltip','Choose a project folder','ButtonPushedFcn',@onBrowse);
    setIcon(browse,'file_open.png');
    open=uibutton(toolbar,'Text','Scan','ButtonPushedFcn',@(~,~) replaceRoot());
    add=uibutton(toolbar,'Text','Add root','Tooltip','Index another project without moving its files','ButtonPushedFcn',@onAdd);
    inventory=uicheckbox(toolbar,'Text','Folder inventory','Value',opts.inventoryFiles);
    verify=uicheckbox(toolbar,'Text','Verify content','Value',opts.verifyContent, ...
        'Tooltip','Hash referenced artifacts, including external files. May read large or cloud-managed files.');
    refresh=uibutton(toolbar,'Text','Refresh','ButtonPushedFcn',@(~,~) refreshAudit());
    stop=uibutton(toolbar,'Text','Stop','Enable','off','ButtonPushedFcn',@(~,~) cancel());
    body=uigridlayout(layout,[1 2]); body.ColumnWidth={440,'1x'}; body.Padding=[0 0 0 0];
    left=uipanel(body,'Title','Subjects, runs, and dependencies');
    leftGrid=uigridlayout(left,[1 1]); leftGrid.Padding=[3 3 3 3];
    tree=uitree(leftGrid,'Multiselect','on','SelectionChangedFcn',@(~,~) onSelect());
    right=uigridlayout(body,[3 1]); right.RowHeight={112,110,'1x'}; right.Padding=[0 0 0 0];
    details=uitextarea(right,'Editable','off','Value',{'No selection'});
    actions=uigridlayout(right,[3 4]); actions.Padding=[0 0 0 0]; actions.ColumnWidth={'1x','1x','1x','1x'};
    openApp=uibutton(actions,'Text','Open in app','Enable','off','ButtonPushedFcn',@onOpenApp);
    duplicate=uibutton(actions,'Text','Duplicate project...','Enable','off','ButtonPushedFcn',@onDuplicate);
    reveal=uibutton(actions,'Text','Reveal in folder','Enable','off','ButtonPushedFcn',@onReveal);
    copy=uibutton(actions,'Text','Copy path','Enable','off','ButtonPushedFcn',@onCopy);
    canonicalButton=uibutton(actions,'Text','Go to tree item','Enable','off','ButtonPushedFcn',@onCanonical);
    rename=uibutton(actions,'Text','Display name...','Enable','off','ButtonPushedFcn',@onRename, ...
        'Tooltip','Change the selected tree item label, not IDs, paths or scientific files');
    backup=uibutton(actions,'Text','Archive / backup...','Enable','off','ButtonPushedFcn',@onBackup, ...
        'Tooltip','Preview and create a new verified snapshot; originals stay in place');
    export=uibutton(actions,'Text','Export audit...','Enable','off','ButtonPushedFcn',@onExport);
    cleanupButton=uibutton(actions,'Text','Cleanup preview...','Enable','off','ButtonPushedFcn',@onCleanupRequest);
    staleButton=uibutton(actions,'Text','Select all stale','ButtonPushedFcn',@(~,~) selectAllStale(), ...
        'Tooltip','Select stale/missing/invalid items within the selected branch, after verifying content. Select Library for all projects.');
    quarantineButton=uibutton(actions,'Text','Open quarantine...','ButtonPushedFcn',@onQuarantine);
    moveButton=uibutton(actions,'Text','Move project...','Enable','off','ButtonPushedFcn',@onMove);
    tabs=uitabgroup(right);
    storageTab=uitab(tabs,'Title','Storage'); storageGrid=uigridlayout(storageTab,[1 1]);
    storage=uitable(storageGrid,'ColumnName',{'File','Category','Size','Location','Relationship','References'}, ...
        'ColumnEditable',false(1,6),'ColumnWidth',{'auto',90,85,95,140,75}, ...
        'CellSelectionCallback',@onFile);
    dependencyTab=uitab(tabs,'Title','Dependencies'); grid=uigridlayout(dependencyTab,[1 1]);
    dependencies=uitable(grid,'ColumnName',{'Relationship','Product','Subject / run','Status'}, ...
        'ColumnEditable',false(1,4),'CellSelectionCallback',@onDependency);
    impactTab=uitab(tabs,'Title','Impact preview'); grid=uigridlayout(impactTab,[1 1]);
    impactTable=uitable(grid,'ColumnName',{'Effect','Product / file','Assessment'},'ColumnEditable',false(1,3));
    issueTab=uitab(tabs,'Title','Issues'); grid=uigridlayout(issueTab,[1 1]);
    issueTable=uitable(grid,'ColumnName',{'Severity','Issue','File'},'ColumnEditable',false(1,3));
    footer=uitextarea(layout,'Editable','off','Value',{'Browsing is read-only | No ownership or deletion safety established.'});
    fileRows=[]; dependencyRows=[]; selectedPath='';
    menu=uicontextmenu(fig);
    uimenu(menu,'Text','Reveal in folder','MenuSelectedFcn',@onReveal);
    uimenu(menu,'Text','Copy path','MenuSelectedFcn',@onCopy);
    uimenu(menu,'Text','Go to tree item','MenuSelectedFcn',@onCanonical);
    uimenu(menu,'Text','Display name...','MenuSelectedFcn',@onRename);
    uimenu(menu,'Text','Archive / backup...','MenuSelectedFcn',@onBackup);
    uimenu(menu,'Text','Open in app','MenuSelectedFcn',@onOpenApp);
    uimenu(menu,'Text','Duplicate project...','MenuSelectedFcn',@onDuplicate);
    uimenu(menu,'Text','Cleanup preview...','MenuSelectedFcn',@onCleanupRequest);
    uimenu(menu,'Text','Move project...','MenuSelectedFcn',@onMove);
    tree.ContextMenu=menu;
    app=struct('Figure',fig,'Tree',tree,'Details',details,'StorageTable',storage, ...
        'DependencyTable',dependencies,'ImpactTable',impactTable,'IssueTable',issueTable, ...
        'Footer',footer,'Refresh',@refreshAudit,'GetAudit',@getAudit,'SelectArtifact',@selectArtifact, ...
        'ExportReport',@exportReport,'InventoryCheckBox',inventory,'VerifyCheckBox',verify, ...
        'PathField',pathField,'Tabs',tabs,'DisplayNameButton',rename,'BackupButton',backup, ...
        'SetDisplayName',@setDisplayName,'PlanBackup',@planSelectionBackup,'CreateBackup',@createBackup, ...
        'OpenInAppButton',openApp,'DuplicateProjectButton',duplicate,'OpenInApp',@openInApp, ...
        'GetOpenTarget',@openTarget,'PlanDuplicate',@planDuplicate,'DuplicateProject',@createDuplicate);
    app.SetOpenProjectFcn=@setOpenProjectFcn;
    app.CleanupButton=cleanupButton; app.SelectStaleButton=staleButton;
    app.QuarantineButton=quarantineButton; app.MoveProjectButton=moveButton;
    app.SelectArtifacts=@selectArtifacts; app.SelectAllStale=@selectAllStale;
    app.PlanCleanup=@planCleanup; app.Quarantine=@executeCleanup;
    app.PlanMove=@planMove; app.MoveProject=@executeMove;
    setappdata(fig,'nhpulseInspector',app);
    refreshAudit();

    function value=getAudit(), value=audit; end
    function setOpenProjectFcn(callback)
        if ~isempty(callback)&&~isa(callback,'function_handle'), error('nhpulseStorageInspector:InvalidCallback','Expected a function handle.'); end
        opts.openProjectFcn=callback;
    end
    function completed=refreshAudit()
        completed=false; if busy, return; end
        if isempty(roots)
            if isfolder(pathField.Value), roots={pathField.Value};
            else, footer.Value={'Choose or add an active project folder.'}; return; end
        end
        busy=true; stopped=false; toggle(true); cleanup=onCleanup(@() finish());
        try
            candidate=nhpulseAuditStorage(roots,'inventoryFiles',inventory.Value, ...
                'verifyContent',verify.Value,'progressFcn',@progress,'verbose',false);
            audit=candidate; roots=audit.roots; rebuildTree();
            completed=true;
            mode='Content not verified'; if verify.Value, mode='Content fingerprints checked'; end
            scope='Folder inventory (.git/lib excluded)';
            if ~inventory.Value, scope='Registered/referenced files only'; end
            if ~audit.inventoryComplete, scope='PARTIAL inventory: scan limit reached'; end
            footer.Value={sprintf('Browsing is read-only | %d roots | %d runs | %d artifacts | In-scope %s | External references %s', ...
                numel(roots),numel(audit.runs),numel(audit.artifacts), ...
                formatBytes(audit.summary.insideLogicalBytes),formatBytes(audit.summary.externalLogicalBytes)), ...
                [mode ' | ' scope ' | Unregistered/unshared does not mean safe to delete.']};
        catch err
            if ~isempty(audit), roots=audit.roots; end
            if ~isgraphics(fig), return; end
            if strcmp(err.identifier,'nhpulseStorageInspector:Cancelled')
                footer.Value={'Audit cancelled. Previous snapshot retained; partial results were not published.'};
            elseif strcmp(fig.Visible,'on'), uialert(fig,err.message,'Storage audit failed');
            else, rethrow(err); end
        end
        clear cleanup;
    end
    function progress(message)
        if ~isgraphics(fig)||stopped, error('nhpulseStorageInspector:Cancelled','Audit cancelled.'); end
        footer.Value={message;'Read-only | External directories are not scanned.'}; drawnow;
    end
    function cancel(), stopped=true; end
    function toggle(value)
        controls={open,add,browse,refresh,export,inventory,verify,rename,backup,openApp,duplicate, ...
            cleanupButton,staleButton,quarantineButton,moveButton};
        for c=1:numel(controls)
            control=controls{c};
            if value, control.Enable='off'; else, control.Enable='on'; end
        end
        stop.Enable=onOff(value);
    end
    function finish()
        busy=false; if isgraphics(fig), toggle(false); onSelect(); end
    end
    function rebuildTree()
        delete(tree.Children); nodes=cell(1,numel(audit.artifacts));
        library=uitreenode(tree,'Text',sprintf('Library (%d roots)',numel(roots)), ...
            'NodeData',selection(1:numel(audit.artifacts),1:numel(audit.files),'library',false));
        setNodeIcon(library,'foldericon.gif'); runNodes=cell(1,numel(audit.runs));
        runRoots=zeros(1,numel(audit.runs));
        for k=1:numel(audit.runs)
            matches=find(cellfun(@(root) inFolder(audit.runs(k).manifestFile,root),roots));
            [~,nearest]=max(cellfun(@numel,roots(matches)));
            runRoots(k)=matches(nearest);
        end
        for r=1:numel(roots)
            inRoot=[audit.runs(runRoots==r).artifactIndices];
            rootData=selection(inRoot,[],'project',false); rootData.path=roots{r};
            rootData=named(rootData,roots{r},'project','project'); rootData.rootIndex=r;
            [~,folderName]=fileparts(roots{r});
            rootText=audit.rootLabels{r};
            if ~strcmp(rootText,folderName)
                rootText=sprintf('%s [%s]',rootText,folderName);
            end
            rootNode=uitreenode(library,'Text',rootText,'NodeData',rootData);
            setNodeIcon(rootNode,'foldericon.gif'); subjects={}; subjectNodes={};
            projectPaths={}; projectNodes={};
            for k=1:numel(audit.runs)
                run=audit.runs(k); if runRoots(k)~=r, continue; end
                ownerNode=rootNode;
                if ~strcmp(run.nameRoot,roots{r})
                    owner=find(strcmp(projectPaths,run.nameRoot),1);
                    if isempty(owner)
                        owner=numel(projectPaths)+1; projectPaths{owner}=run.nameRoot;
                        runIndices=find(strcmp({audit.runs.nameRoot},run.nameRoot));
                        projectData=selection([audit.runs(runIndices).artifactIndices],[], ...
                            'project',false);
                        projectData.path=run.nameRoot; projectData.runIndices=runIndices;
                        projectData=named(projectData,run.nameRoot,'project','project');
                        label='';
                        try, label=nhpulseDisplayNames('get',run.nameRoot,'project','project');
                        catch, end % The audit already reports unreadable display-name metadata.
                        [~,leaf]=fileparts(run.nameRoot);
                        if isempty(label), label=leaf;
                        elseif ~strcmp(label,leaf), label=sprintf('%s [%s]',label,leaf); end
                        projectNodes{owner}=uitreenode(rootNode,'Text',label,'NodeData',projectData);
                        setNodeIcon(projectNodes{owner},'foldericon.gif');
                    end
                    ownerNode=projectNodes{owner};
                end
                subjectKey=[run.nameRoot ':' run.subjectId]; s=find(strcmp(subjects,subjectKey),1);
                if isempty(s)
                    subjects{end+1}=subjectKey; s=numel(subjects);
                    ids=find(strcmp({audit.artifacts.subjectId},run.subjectId)& ...
                        strcmp({audit.artifacts.nameRoot},run.nameRoot)&ismember(1:numel(audit.artifacts),inRoot));
                    subjectData=named(selection(ids,[],'subject',false),run.nameRoot,'subject',run.subjectId);
                    subjectData.runIndices=[];
                    subjectNodes{s}=uitreenode(ownerNode,'Text',run.subjectLabel,'NodeData',subjectData);
                    setNodeIcon(subjectNodes{s},'foldericon.gif');
                end
                subjectData=subjectNodes{s}.NodeData; subjectData.runIndices(end+1)=k; subjectNodes{s}.NodeData=subjectData;
                runData=named(selection(run.artifactIndices,[],'run',false),run.nameRoot,'run',run.runId);
                runData.runIndices=k;
                runNodes{k}=uitreenode(subjectNodes{s},'Text',run.runLabel, ...
                    'NodeData',runData);
                setNodeIcon(runNodes{k},'foldericon.gif');
            end
            unregistered=find(arrayfun(@(f) inFolder(f.path,roots{r})&&isempty(f.artifactIndices),audit.files));
            uitreenode(rootNode,'Text',sprintf('Other inventoried files (%d)',numel(unregistered)), ...
                'NodeData',selection([],unregistered,'files',false));
            expand(rootNode);
        end
        for a=1:numel(audit.artifacts), place(a,[]); end
        for a=1:numel(audit.artifacts)
            for secondaryParent=reshape(setdiff(audit.artifacts(a).parents,audit.artifacts(a).primaryParent),1,[])
                link=uitreenode(nodes{secondaryParent},'Text',['Reference: ' audit.artifacts(a).label], ...
                    'NodeData',named(selection(a,[],'artifact',true),audit.artifacts(a).nameRoot, ...
                    'artifact',[audit.artifacts(a).runId ':' audit.artifacts(a).artifactId])); setNodeIcon(link,'chain.gif');
            end
        end
        expand(library); tree.SelectedNodes=library; onSelect();
        function node=place(index,ancestors)
            if ~isempty(nodes{index}), node=nodes{index}; return; end
            item=audit.artifacts(index);
            run=find(strcmp({audit.runs.manifestFile},item.manifestFile),1);
            parent=runNodes{run};
            if item.primaryParent>0 && ~ismember(item.primaryParent,[ancestors index])
                parent=place(item.primaryParent,[ancestors index]);
            end
            file=audit.files(item.fileIndex); shared='';
            if numel(file.artifactIndices)>1, shared=' [shared reference]'; end
            node=uitreenode(parent,'Text',[item.label ' [' item.status ']' shared], ...
                'NodeData',named(selection(index,[],'artifact',false),item.nameRoot,'artifact',[item.runId ':' item.artifactId]));
            nodes{index}=node; setNodeIcon(node,typeIcon(item.type));
        end
    end
    function onSelect()
        if isempty(audit)||isempty(tree.SelectedNodes)
            controls={cleanupButton,moveButton,openApp,duplicate,rename,backup,export};
            for index=1:numel(controls)
                controls{index}.Enable='off';
            end
            staleButton.Enable=onOff(~busy&&~isempty(audit));
            return;
        end
        selected=tree.SelectedNodes(1);
        multiSelection=numel(tree.SelectedNodes)>1;
        if multiSelection
            kinds=arrayfun(@(n) strcmp(n.NodeData.kind,'artifact'),tree.SelectedNodes);
            ids=[];
            for index=1:numel(tree.SelectedNodes)
                ids=union(ids,tree.SelectedNodes(index).NodeData.indices);
            end
            data=selection(ids,[],'artifactSet',false);
        else
            data=selected.NodeData; ids=data.indices;
        end
        cleanupButton.Enable=onOff(~busy&&ismember(data.kind,{'project','subject','run','artifact','artifactSet'})&& ...
            (~multiSelection||all(kinds)));
        canonicalButton.Enable=onOff(data.reference);
        rename.Enable=onOff(~busy&&isfield(data,'nameRoot')&&any(cellfun(@(root) inFolder(data.nameRoot,root),roots)));
        backup.Enable=onOff(~busy&&ismember(data.kind,{'library','project','subject','run','artifact'}));
        canOpen=~multiSelection&&(~strcmp(data.kind,'library')||numel(roots)==1);
        if canOpen
            try, openTarget(); catch, canOpen=false; end
        end
        openApp.Enable=onOff(~busy&&canOpen); duplicate.Enable=onOff(~busy&&canOpen);
        moveButton.Enable=onOff(~busy&&canOpen);
        if strcmp(data.kind,'artifact')
            item=audit.artifacts(ids); selectedPath=item.path;
            details.Value={item.label;['Type: ' item.type ' | Status: ' item.status]; ...
                ['Subject / run: ' item.subjectId ' / ' item.runLabel];item.path; ...
                ['Manifest: ' item.manifestFile]};
        else
            selectionLabel=selected.Text;
            if multiSelection, selectionLabel=sprintf('%d tree items selected',numel(tree.SelectedNodes)); end
            selectedPath=''; details.Value={selectionLabel;sprintf('%d registered artifacts in selection',numel(ids)); ...
                'Shared references appear in multiple branches; all inputs are listed under Dependencies.'};
            if isfield(data,'path')
                selectedPath=data.path; details.Value=[details.Value;{selectedPath}];
            end
        end
        fileRows=data.fileIndices;
        if isempty(fileRows) && ~isempty(ids)
            fileRows=find(arrayfun(@(f) any(ismember(f.artifactIndices,ids)),audit.files));
        end
        cells=cell(numel(fileRows),6);
        for row=1:numel(fileRows)
            file=audit.files(fileRows(row)); [~,stem,ext]=fileparts(file.path);
            sizeText=formatBytes(file.bytes); if ~file.exists, sizeText='MISSING'; end
            cells(row,:)={[stem ext],file.category,sizeText,file.location,file.relationship,numel(file.artifactIndices)};
        end
        storage.Data=cells;
        dependencyRows=[]; depCells=cell(0,4); impactCells=cell(0,3);
        if ~isempty(ids)
            view=nhpulseStorageImpact(audit,ids);
            inputs=[]; consumers=[];
            for a=reshape(ids,1,[]), inputs=union(inputs,audit.artifacts(a).parents); consumers=union(consumers,audit.artifacts(a).children); end
            for relation={'Input','Dependent'}
                list=inputs; if strcmp(relation{1},'Dependent'), list=consumers; end
                for a=reshape(list,1,[])
                    item=audit.artifacts(a); dependencyRows(end+1)=a; %#ok<AGROW>
                    depCells(end+1,:)={relation{1},item.label,[item.subjectId ' / ' item.runLabel],item.status}; %#ok<AGROW>
                end
            end
            for a=reshape(view.upstream,1,[]), impactCells(end+1,:)={'Upstream reference retained',audit.artifacts(a).label,'Outside the selected downstream branch'}; end %#ok<AGROW>
            for a=reshape(view.downstream,1,[]), impactCells(end+1,:)={'Affected if changed',audit.artifacts(a).label,audit.artifacts(a).runLabel}; end %#ok<AGROW>
            for entry=view.referenceFootprint
                impactCells(end+1,:)={'File reference footprint',entry.path,entry.reason}; %#ok<AGROW>
            end
        end
        dependencies.Data=depCells; impactTable.Data=impactCells;
        issueCells=cell(0,3);
        for entry=audit.issues
            if entry.artifactIndex==0 || ismember(entry.artifactIndex,ids)
                issueCells(end+1,:)={entry.severity,entry.message,entry.path}; %#ok<AGROW>
            end
        end
        issueTable.Data=issueCells; updatePathButtons();
    end
    function onFile(~,event)
        if isempty(event.Indices), return; end
        selectedPath=audit.files(fileRows(event.Indices(1,1))).path;
        details.Value={selectedPath;strjoin(audit.files(fileRows(event.Indices(1,1))).evidence,'; ')};
        updatePathButtons();
    end
    function onDependency(~,event)
        if ~isempty(event.Indices), selectArtifact(dependencyRows(event.Indices(1,1))); end
    end
    function selectArtifact(index)
        ancestor=nodes{index}.Parent;
        while isa(ancestor,'matlab.ui.container.TreeNode')
            expand(ancestor); ancestor=ancestor.Parent;
        end
        tree.SelectedNodes=nodes{index}; onSelect();
    end
    function updatePathButtons()
        copy.Enable=onOff(~isempty(selectedPath)); reveal.Enable=onOff(~isempty(selectedPath)&&isfolder(fileparts(selectedPath)));
    end
    function onCanonical(~,~)
        if ~isempty(tree.SelectedNodes)
            data=tree.SelectedNodes(1).NodeData;
            if numel(data.indices)==1, selectArtifact(data.indices); end
        end
    end
    function onCopy(~,~), if ~isempty(selectedPath), clipboard('copy',selectedPath); end; end
    function onReveal(~,~)
        if isempty(selectedPath)||~isfolder(fileparts(selectedPath)), return; end
        folder=fileparts(selectedPath);
        if ispc, winopen(folder);
        else
            quoted=['''' strrep(folder,'''','''"''"''') ''''];
            command='xdg-open'; if ismac, command='open'; end
            system([command ' ' quoted]);
        end
    end
    function onBrowse(~,~)
        folder=uigetdir(pathField.Value,'Select project/output folder');
        if ~isequal(folder,0), pathField.Value=folder; replaceRoot(); end
    end
    function replaceRoot(), roots={pathField.Value}; refreshAudit(); end
    function onAdd(~,~)
        folder=uigetdir(pathField.Value,'Add project/output folder to library');
        if ~isequal(folder,0), roots=unique([roots {folder}],'stable'); refreshAudit(); end
    end
    function target=openTarget()
        if numel(tree.SelectedNodes)~=1
            error('nhpulseStorageInspector:SingleSelection','Select one project, run, or artifact for this action.');
        end
        if isempty(tree.SelectedNodes), error('nhpulseStorageInspector:NoProject','Select a project, subject, run or artifact.'); end
        node=tree.SelectedNodes(1); data=node.NodeData;
        target=struct('projectRoot','','runId','','manifestFile','','subjectId','','artifactId','');
        switch data.kind
            case 'library'
                if numel(roots)~=1, error('nhpulseStorageInspector:AmbiguousProject','Select one project in the tree.'); end
                target.projectRoot=roots{1};
            case 'project', target.projectRoot=data.path;
            case 'subject', target.projectRoot=data.nameRoot; target.subjectId=data.nameKey;
            case 'run'
                item=audit.runs(data.runIndices); target.projectRoot=item.projectRoot;
                target.runId=item.runId; target.manifestFile=item.manifestFile; target.subjectId=item.subjectId;
            case 'artifact'
                item=audit.artifacts(data.indices); target.projectRoot=item.nameRoot;
                target.runId=item.runId; target.manifestFile=item.manifestFile;
                target.subjectId=item.subjectId; target.artifactId=item.artifactId;
            otherwise
                while isa(node.Parent,'matlab.ui.container.TreeNode')
                    node=node.Parent; parentData=node.NodeData;
                    if strcmp(parentData.kind,'project'), target.projectRoot=parentData.path; break; end
                end
        end
        if isempty(target.projectRoot)||~isfolder(target.projectRoot)
            error('nhpulseStorageInspector:ProjectMissing','The owning project folder is missing.');
        end
        nhpulseStorageInternal('assertProject',target.projectRoot);
    end
    function opened=openInApp()
        if busy, error('nhpulseStorageInspector:Busy','Wait for the current operation.'); end
        target=openTarget(); opened=[];
        if ~isempty(opts.openProjectFcn)
            opened=opts.openProjectFcn(target);
        else
            candidates=findall(groot,'Type','figure'); eligible=[];
            for k=1:numel(candidates)
                if isappdata(candidates(k),'nhpulseApplication'), eligible(end+1)=k; end %#ok<AGROW>
            end
            if numel(eligible)==1, opened=getappdata(candidates(eligible),'nhpulseApplication'); end
            if isempty(opened), opened=nhpulseApp(target.projectRoot,'visible',char(fig.Visible)); end
            opened.OpenProject(target.projectRoot,'runId',target.runId,'manifestFile',target.manifestFile, ...
                'subjectId',target.subjectId,'artifactId',target.artifactId);
        end
        if strcmp(fig.Visible,'on'), opened.Figure.Visible='on'; figure(opened.Figure); end
        footer.Value={['Opened in main app: ' target.projectRoot]};
    end
    function onOpenApp(~,~)
        try, openInApp(); catch err, showError(err,'Could not open project'); end
    end
    function plan=planDuplicate(destination,varargin)
        target=openTarget();
        plan=nhpulsePlanProjectDuplicate(target.projectRoot,destination,varargin{:});
    end
    function result=createDuplicate(plan)
        if busy, error('nhpulseStorageInspector:Busy','Wait for the current operation.'); end
        busy=true; stopped=false; toggle(true); cleanup=onCleanup(@() finish());
        result=nhpulseDuplicateProject(plan,'progressFcn',@backupProgress);
        footer.Value={['Independent project created: ' result.projectRoot]};
    end
    function onDuplicate(~,~)
        if busy, return; end
        try
            target=openTarget();
            parent=uigetdir(fileparts(target.projectRoot),'Choose the new project parent folder');
            if isequal(parent,0), return; end
            label=nhpulseDisplayNames('get',target.projectRoot,'project','project');
            if isempty(label), [~,label]=fileparts(target.projectRoot); end
            label=[label(1:min(numel(label),150)) ' (copy)'];
            answer=inputdlg({'New folder name','New project display name'},'Duplicate entire project',[1 65], ...
                {['project-' char(datetime('now','Format','yyyyMMdd-HHmmss'))],label});
            if isempty(answer), return; end
            leaf=strtrim(answer{1});
            if isempty(leaf)||ismember(leaf,{'.','..'})||~isempty(regexp(leaf,'[\\/:*?"<>|\x00-\x1f]','once'))
                error('nhpulseStorageInspector:InvalidName','Use a new folder name, not a path.');
            end
            if strcmp(fig.Visible,'on')&&~nhpulseConfirmProjectDuplication(), return; end
            busy=true; stopped=false; toggle(true); guard=onCleanup(@() finish());
            plan=nhpulsePlanProjectDuplicate(target.projectRoot,fullfile(parent,leaf), ...
                'displayName',answer{2},'progressFcn',@backupProgress);
            stop.Enable='off';
            footer.Value={'Review the duplicate preview. No files have been copied yet.'};
            accepted=nhpulseProjectDuplicatePreview(plan);
            clear guard;
            if ~accepted||~isgraphics(fig), return; end
            result=createDuplicate(plan);
            roots=unique([roots {result.projectRoot}],'stable'); refreshAudit();
            data=named(selection([],[],'project',false),result.projectRoot,'project','project');
            if restoreNamed(tree,data), openInApp(); end
        catch err, showError(err,'Project duplication not completed'); end
    end
    function onRename(~,~)
        if isempty(tree.SelectedNodes), return; end
        data=tree.SelectedNodes(1).NodeData;
        if ~isfield(data,'nameRoot'), return; end
        try
            [value,info]=nhpulseDisplayNames('get',data.nameRoot,data.nameKind,data.nameKey);
            if isempty(value)
                value=tree.SelectedNodes(1).Text;
                if strcmp(data.kind,'artifact'), value=audit.artifacts(data.indices).label; end
            end
            answer=inputdlg({'Display name (blank restores original)'},'Change display name',[1 68],{value});
            if isempty(answer), return; end
            setDisplayName(answer{1},'expectedRevision',info.revision);
        catch err, showError(err,'Display name not changed'); end
    end
    function setDisplayName(name,varargin)
        if busy||isempty(tree.SelectedNodes), error('nhpulseStorageInspector:Busy','Select an item after the current operation finishes.'); end
        data=tree.SelectedNodes(1).NodeData;
        if ~isfield(data,'nameRoot')||~any(cellfun(@(root) inFolder(data.nameRoot,root),roots))
            error('nhpulseStorageInspector:NameScope','Select a project, subject, run, or artifact inside the indexed roots.');
        end
        nhpulseDisplayNames('set',data.nameRoot,data.nameKind,data.nameKey,name,varargin{:});
        refreshAudit(); restoreNamed(tree,data);
        footer.Value={'Display name recorded. IDs, tags, files, dependencies and artifact fingerprints are unchanged.'};
    end
    function selectArtifacts(indices)
        if busy, error('nhpulseStorageInspector:Busy','Wait for the current operation.'); end
        if isempty(indices), tree.SelectedNodes=[]; onSelect(); return; end
        validateattributes(indices,{'numeric'},{'vector','integer','positive','<=',numel(nodes)});
        for index=reshape(unique(indices),1,[])
            parent=nodes{index}.Parent;
            while isa(parent,'matlab.ui.container.TreeNode')
                expand(parent); parent=parent.Parent;
            end
        end
        tree.SelectedNodes=[nodes{unique(indices)}]; onSelect();
    end
    function selectAllStale()
        if busy, return; end
        if isempty(audit)||isempty(tree.SelectedNodes)
            footer.Value={'Select a project, subject, run, artifact branch, or Library first.'}; return;
        end
        allowed=[];
        for k=1:numel(tree.SelectedNodes)
            data=tree.SelectedNodes(k).NodeData;
            if ~ismember(data.kind,{'library','project','subject','run','artifact'}), continue; end
            allowed=union(allowed,data.indices);
        end
        queue=allowed;
        while ~isempty(queue)
            next=setdiff(unique([audit.artifacts(queue).children]),allowed);
            allowed=union(allowed,next); queue=next;
        end
        references=audit.artifacts(allowed);
        verify.Value=true;
        if ~refreshAudit(), return; end
        inScope=false(1,numel(audit.artifacts));
        for k=1:numel(references)
            inScope=inScope|(strcmp({audit.artifacts.manifestFile},references(k).manifestFile)& ...
                strcmp({audit.artifacts.artifactId},references(k).artifactId));
        end
        indices=find(inScope&~strcmp({audit.artifacts.status},'current'));
        selectArtifacts(indices);
        footer.Value={sprintf('%d stale/missing/invalid artifacts selected within the chosen branch after content verification.',numel(indices)); ...
            'Choose Cleanup preview to inspect downstream effects. Nothing has been removed.'};
    end
    function plan=planCleanup(varargin)
        if busy||isempty(audit)||isempty(tree.SelectedNodes)
            error('nhpulseStorageInspector:NoSelection','Select artifacts, a run, subject, or project first.');
        end
        selected=tree.SelectedNodes;
        if numel(selected)>1
            if ~all(arrayfun(@(n) strcmp(n.NodeData.kind,'artifact'),selected))
                error('nhpulseStorageInspector:MixedSelection','Multi-select individual artifacts only. Select a project alone for whole-folder cleanup.');
            end
            ids=[];
            for k=1:numel(selected), ids=union(ids,selected(k).NodeData.indices); end
            args={'scope','artifacts','indices',ids};
        else
            data=selected.NodeData;
            switch data.kind
                case 'project', args={'scope','projects','projectRoots',{data.path}};
                case {'subject','run','artifact'}, args={'scope','artifacts','indices',data.indices};
                otherwise, error('nhpulseStorageInspector:CleanupScope','Select a project, run, subject, or artifacts, not the entire library.');
            end
        end
        destination=nhpulseCleanupInternal('defaultQuarantineRoot',audit.roots,quarantineLibrary);
        busy=true; stopped=false; toggle(true); cleanup=onCleanup(@() finish());
        plan=nhpulsePlanCleanup(audit,args{:},'quarantineRoot',destination, ...
            'progressFcn',@lifecycleProgress,varargin{:});
    end
    function onCleanupRequest(~,~)
        if busy, return; end
        try
            footer.Value={'Preparing read-only cleanup decisions...'}; drawnow;
            plan=planCleanup();
            if nhpulseCleanupPreview(plan), executeCleanup(plan); end
        catch err, showError(err,'Cleanup not completed'); end
    end
    function result=executeCleanup(plan)
        if busy, error('nhpulseStorageInspector:Busy','Wait for the current operation.'); end
        busy=true; stopped=false; toggle(true); cleanup=onCleanup(@() finish());
        result=nhpulseQuarantine(plan,'confirm',true,'progressFcn',@lifecycleProgress);
        quarantineLibrary=plan.quarantineRoot;
        clear cleanup; refreshAfterLifecycle();
        footer.Value={['Quarantined: ' result.folder]; ...
            'No permanent deletion. Open quarantine to preview restore or purge. Refresh the main app before further work.'};
    end
    function onQuarantine(~,~)
        if busy, return; end
        if ~isfolder(quarantineLibrary)
            folder=uigetdir(fileparts(quarantineLibrary),'Choose an existing NHPulse quarantine library');
            if isequal(folder,0), return; end
            quarantineLibrary=folder;
        end
        try, nhpulseQuarantineManager(quarantineLibrary);
        catch err, showError(err,'Could not open quarantine'); end
    end
    function lifecycleProgress(message)
        if ~isgraphics(fig)||stopped, error('nhpulseStorageInspector:Cancelled','Lifecycle operation cancelled; inspect its quarantine receipt.'); end
        footer.Value={message}; drawnow;
    end
    function refreshAfterLifecycle()
        roots=roots(cellfun(@isfolder,roots));
        if isempty(roots)
            audit=[]; nodes={}; delete(tree.Children);
            storage.Data=cell(0,6); dependencies.Data=cell(0,4); impactTable.Data=cell(0,3); issueTable.Data=cell(0,3);
            onSelect();
        else, refreshAudit(); end
    end
    function plan=planMove(destination,varargin)
        if busy||numel(tree.SelectedNodes)~=1, error('nhpulseStorageInspector:NoSelection','Select one owning project or its product.'); end
        target=openTarget();
        busy=true; stopped=false; toggle(true); cleanup=onCleanup(@() finish());
        plan=nhpulsePlanProjectMove(audit,target.projectRoot,destination,varargin{:});
    end
    function result=executeMove(plan)
        if busy, error('nhpulseStorageInspector:Busy','Wait for the current operation.'); end
        busy=true; stopped=false; toggle(true); cleanup=onCleanup(@() finish());
        result=nhpulseMoveProject(plan,'confirm',true,'progressFcn',@lifecycleProgress);
        quarantineLibrary=plan.cleanup.quarantineRoot;
        roots=unique([roots {result.projectRoot}],'stable');
        clear cleanup; refreshAfterLifecycle();
        footer.Value={['Verified destination: ' result.projectRoot];result.warning};
        if result.sourceQuarantined, footer.Value=[footer.Value;{'Original project is quarantined, not permanently deleted.'}]; end
    end
    function onMove(~,~)
        if busy||numel(tree.SelectedNodes)~=1, return; end
        try
            target=openTarget();
            parent=uigetdir(fileparts(target.projectRoot),'Choose destination parent for moved project');
            if isequal(parent,0), return; end
            [~,leaf]=fileparts(target.projectRoot);
            answer=inputdlg({'New destination folder name'},'Move project',[1 65],{leaf});
            if isempty(answer), return; end
            leaf=strtrim(answer{1});
            if isempty(leaf)||ismember(leaf,{'.','..'})||~isempty(regexp(leaf,'[\\/:*?"<>|\x00-\x1f]','once'))
                error('nhpulseStorageInspector:InvalidFolder','Use a new folder name, not a path.');
            end
            label=nhpulseDisplayNames('get',target.projectRoot,'project','project');
            plan=planMove(fullfile(parent,leaf),'displayName',label,'progressFcn',@progress);
            if ~isempty(plan.blockedReasons), error('nhpulseStorageInspector:MoveBlocked','%s',strjoin(plan.blockedReasons,newline)); end
            approved=nhpulseProjectDuplicatePreview(plan.duplicate);
            if isempty(approved)||~nhpulseCleanupPreview(plan.cleanup), return; end
            executeMove(plan);
        catch err, showError(err,'Move not completed'); end
    end
    function [scope,indices,selectionAudit]=backupScope()
        if isempty(tree.SelectedNodes), error('nhpulseStorageInspector:NoSelection','Select a folder, run or product.'); end
        data=tree.SelectedNodes(1).NodeData;
        selectionAudit=audit;
        switch data.kind
            case 'library', scope='roots'; indices=1:numel(roots);
            case 'project'
                if isfield(data,'rootIndex'), scope='roots'; indices=data.rootIndex;
                else
                    selectionAudit.roots{end+1}=data.path;
                    selectionAudit.rootLabels{end+1}=tree.SelectedNodes(1).Text;
                    scope='roots'; indices=numel(selectionAudit.roots);
                end
            case {'subject','run'}, scope='runs'; indices=data.runIndices;
            case 'artifact', scope='artifacts'; indices=data.indices;
            otherwise, error('nhpulseStorageInspector:BackupScope','Select a folder, subject, run or artifact in the tree.');
        end
    end
    function value=planSelectionBackup(destination,varargin)
        [scope,indices,selectionAudit]=backupScope();
        value=nhpulsePlanBackup(selectionAudit,destination,'scope',scope,'indices',indices,varargin{:});
    end
    function onBackup(~,~)
        if busy, return; end
        home=char(java.lang.System.getProperty('user.home'));
        parent=uigetdir(home,'Choose backup destination parent (outside inspected folders)');
        if isequal(parent,0), return; end
        answer=inputdlg({'New snapshot folder name'},'Archive / backup',[1 60], ...
            {['backup-' char(datetime('now','Format','yyyyMMdd-HHmmss'))]});
        if isempty(answer), return; end
        leaf=strtrim(answer{1});
        if isempty(leaf)||ismember(leaf,{'.','..'})||~isempty(regexp(leaf,'[\\/:*?"<>|\x00-\x1f]','once'))
            uialert(fig,'Use a new folder name, not a path.','Invalid snapshot name'); return;
        end
        try
            previous=tree.SelectedNodes(1).NodeData;
            if ~refreshAudit(), return; end
            if ~strcmp(previous.kind,'library')&&~restoreNamed(tree,previous)
                error('nhpulseStorageInspector:SelectionChanged','The selected item is no longer present. Select it again before backing up.');
            end
            [scope,indices,selectionAudit]=backupScope();
            plan=nhpulseBackupPreview(selectionAudit,scope,indices,fullfile(parent,leaf));
            if ~isempty(plan), createBackup(plan); end
        catch err, showError(err,'Backup not completed'); end
    end
    function result=createBackup(plan)
        if busy, error('nhpulseStorageInspector:Busy','Wait for the current operation.'); end
        busy=true; stopped=false; toggle(true); cleanup=onCleanup(@() finish());
        footer.Value={'Preparing backup...';'Checking source paths before copying. Originals remain in place.'}; drawnow;
        result=nhpulseCreateBackup(plan,'progressFcn',@backupProgress,'verbose',false);
        footer.Value={sprintf('Verified backup: %d files, %s',result.fileCount,formatBytes(result.logicalBytes));result.folder};
    end
    function backupProgress(event)
        if ~isgraphics(fig)||stopped, error('nhpulseStorageInspector:Cancelled','Backup cancelled.'); end
        percent=100*event.bytesDone/max(1,event.totalBytes);
        footer.Value={sprintf('%s | %.0f%% | File %d/%d',event.phase,percent,event.fileIndex,event.fileCount);event.message};
        drawnow;
    end
    function showError(err,title)
        if strcmp(fig.Visible,'on'), uialert(fig,err.message,title);
        else, rethrow(err); end
    end
    function onExport(~,~)
        [name,folder]=uiputfile('*.json','Export new audit report outside inspected folders','nhpulse-storage-audit.json');
        if isequal(name,0), return; end
        try, exportReport(fullfile(folder,name));
        catch err, uialert(fig,err.message,'Export not written'); end
    end
    function exportReport(file)
        if isempty(audit), error('nhpulseStorageInspector:NoAudit','No completed audit to export.'); end
        file=absolute(file);
        if isfile(file)||isfolder(file)|| ...
                any(cellfun(@(root) inFolder(file,root),audit.roots))|| ...
                any(cellfun(@(path) strcmp(absolute(path),file),{audit.files.path}))
            error('nhpulseStorageInspector:UnsafeExport','Choose a NEW report outside the inspected folders. Existing files are never overwritten.');
        end
        fid=fopen(file,'w','n','UTF-8');
        if fid<0, error('nhpulseStorageInspector:ExportFailed','Could not create the report.'); end
        cleanup=onCleanup(@() fclose(fid)); fprintf(fid,'%s\n',jsonencode(audit,'PrettyPrint',true));
        footer.Value={'Audit exported. The report contains local paths; review before sharing.'};
    end
end
function value=selection(indices,fileIndices,kind,reference)
    value=struct('indices',indices,'fileIndices',fileIndices,'kind',kind,'reference',reference);
end
function data=named(data,root,kind,key)
    data.nameRoot=root; data.nameKind=kind; data.nameKey=key;
end
function found=restoreNamed(parent,data)
    found=false;
    for node=reshape(parent.Children,1,[])
        item=node.NodeData;
        if isfield(item,'nameRoot')&&strcmp(item.nameRoot,data.nameRoot)&& ...
                strcmp(item.nameKind,data.nameKind)&&strcmp(item.nameKey,data.nameKey)&&~item.reference
            tree=ancestorTree(node); tree.SelectedNodes=node;
            current=node.Parent;
            while isa(current,'matlab.ui.container.TreeNode'), expand(current); current=current.Parent; end
            tree.SelectionChangedFcn(tree,[]); found=true; return;
        end
        if restoreNamed(node,data), found=true; return; end
    end
end
function tree=ancestorTree(node)
    tree=node.Parent;
    while isa(tree,'matlab.ui.container.TreeNode'), tree=tree.Parent; end
end
function value=onOff(flag)
    value='off'; if flag, value='on'; end
end
function value=formatBytes(bytes)
    if ~isfinite(bytes), value='Unknown'; return; end
    units={'B','KiB','MiB','GiB','TiB'}; k=1;
    while bytes>=1024 && k<numel(units), bytes=bytes/1024; k=k+1; end
    value=sprintf('%.3g %s',bytes,units{k});
end
function tf=inFolder(file,root)
    file=absolute(file); root=absolute(root);
    tf=strcmp(file,root)||startsWith(file,[root filesep]);
end
function file=absolute(file)
    file=char(file);
    if isempty(regexp(file,'^([A-Za-z]:[\\/]|[\\/])','once')), file=fullfile(pwd,file); end
    file=char(java.io.File(file).getCanonicalPath()); if ispc, file=lower(file); end
end
function setNodeIcon(node,name)
    file=fullfile(matlabroot,'toolbox','matlab','icons',name);
    if isfile(file), node.Icon=file; end
end
function setIcon(button,name)
    file=fullfile(matlabroot,'toolbox','matlab','icons',name);
    if isfile(file), button.Icon=file; button.Text=''; end
end
function icon=typeIcon(type)
    icon='boardicon.gif';
    if any(contains(type,{'anatomy','segmentation'})), icon='HDF_grid.gif';
    elseif any(contains(type,{'scalp','Geometry','Stl'})), icon='HDF_object02.gif';
    elseif any(contains(type,{'Layout','Montage'})), icon='HDF_point.gif';
    elseif any(contains(type,{'leadField','Prediction'})), icon='figureicon.gif';
    elseif contains(type,'exclusion'), icon='dialog_warning_16.png'; end
end
