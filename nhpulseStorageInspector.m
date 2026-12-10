function app=nhpulseStorageInspector(projectRoots,varargin)
% NHPULSESTORAGEINSPECTOR Read-only CAD-style dependency and storage explorer.
% app=nhpulseStorageInspector(folderOrCellArray) does not alter project files.
% Options: visible, inventoryFiles, verifyContent. Export is explicit and must
% create a NEW report outside the inspected roots. No lifecycle actions exist.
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
    parse(p,varargin{:}); opts=p.Results;
    roots=cellstr(projectRoots); audit=[]; nodes={}; stopped=false; busy=false;
    fig=acsUiFigure('Name','NHPulse Storage Inspector','Position',[80 80 1320 780], ...
        'Visible',char(opts.visible));
    layout=uigridlayout(fig,[3 1]); layout.RowHeight={38,'1x',42}; layout.Padding=[10 8 10 8];
    toolbar=uigridlayout(layout,[1 8]); toolbar.Padding=[0 0 0 0];
    toolbar.ColumnWidth={'1x',36,60,86,110,126,70,36};
    pathField=uieditfield(toolbar,'Value',roots{1},'Tooltip','Project/output folder; Open replaces the indexed library');
    browse=uibutton(toolbar,'Text','...','Tooltip','Choose a project folder','ButtonPushedFcn',@onBrowse);
    setIcon(browse,'file_open.png');
    open=uibutton(toolbar,'Text','Open','ButtonPushedFcn',@(~,~) replaceRoot());
    add=uibutton(toolbar,'Text','Add root','Tooltip','Index another project without moving its files','ButtonPushedFcn',@onAdd);
    inventory=uicheckbox(toolbar,'Text','Folder inventory','Value',opts.inventoryFiles);
    verify=uicheckbox(toolbar,'Text','Verify content','Value',opts.verifyContent, ...
        'Tooltip','Hash referenced artifacts, including external files. May read large or cloud-managed files.');
    refresh=uibutton(toolbar,'Text','Refresh','ButtonPushedFcn',@(~,~) refreshAudit());
    stop=uibutton(toolbar,'Text','Stop','Enable','off','ButtonPushedFcn',@(~,~) cancel());
    body=uigridlayout(layout,[1 2]); body.ColumnWidth={440,'1x'}; body.Padding=[0 0 0 0];
    left=uipanel(body,'Title','Subjects, runs, and dependencies');
    leftGrid=uigridlayout(left,[1 1]); leftGrid.Padding=[3 3 3 3];
    tree=uitree(leftGrid,'SelectionChangedFcn',@(~,~) onSelect());
    right=uigridlayout(body,[3 1]); right.RowHeight={112,32,'1x'}; right.Padding=[0 0 0 0];
    details=uitextarea(right,'Editable','off','Value',{'No selection'});
    actions=uigridlayout(right,[1 4]); actions.Padding=[0 0 0 0]; actions.ColumnWidth={120,100,140,'1x'};
    reveal=uibutton(actions,'Text','Reveal in folder','Enable','off','ButtonPushedFcn',@onReveal);
    copy=uibutton(actions,'Text','Copy path','Enable','off','ButtonPushedFcn',@onCopy);
    canonicalButton=uibutton(actions,'Text','Go to tree item','Enable','off','ButtonPushedFcn',@onCanonical);
    export=uibutton(actions,'Text','Export audit...','Enable','off','ButtonPushedFcn',@onExport);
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
    footer=uitextarea(layout,'Editable','off','Value',{'Read-only | No ownership or deletion safety established.'});
    fileRows=[]; dependencyRows=[]; selectedPath='';
    menu=uicontextmenu(fig);
    uimenu(menu,'Text','Reveal in folder','MenuSelectedFcn',@onReveal);
    uimenu(menu,'Text','Copy path','MenuSelectedFcn',@onCopy);
    uimenu(menu,'Text','Go to tree item','MenuSelectedFcn',@onCanonical);
    tree.ContextMenu=menu;
    app=struct('Figure',fig,'Tree',tree,'Details',details,'StorageTable',storage, ...
        'DependencyTable',dependencies,'ImpactTable',impactTable,'IssueTable',issueTable, ...
        'Footer',footer,'Refresh',@refreshAudit,'GetAudit',@getAudit,'SelectArtifact',@selectArtifact, ...
        'ExportReport',@exportReport,'InventoryCheckBox',inventory,'VerifyCheckBox',verify, ...
        'PathField',pathField,'Tabs',tabs);
    refreshAudit();

    function value=getAudit(), value=audit; end
    function refreshAudit()
        if busy, return; end
        busy=true; stopped=false; toggle(true); cleanup=onCleanup(@() finish());
        try
            candidate=nhpulseAuditStorage(roots,'inventoryFiles',inventory.Value, ...
                'verifyContent',verify.Value,'progressFcn',@progress,'verbose',false);
            audit=candidate; roots=audit.roots; rebuildTree();
            mode='Content not verified'; if verify.Value, mode='Content fingerprints checked'; end
            scope='Folder inventory (.git/lib excluded)';
            if ~inventory.Value, scope='Registered/referenced files only'; end
            if ~audit.inventoryComplete, scope='PARTIAL inventory: scan limit reached'; end
            footer.Value={sprintf('Read-only | %d roots | %d runs | %d artifacts | In-scope %s | External references %s', ...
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
        controls={open,add,browse,refresh,export,inventory,verify};
        for c=1:numel(controls)
            control=controls{c};
            if value, control.Enable='off'; else, control.Enable='on'; end
        end
        stop.Enable=onOff(value);
    end
    function finish()
        busy=false; if isgraphics(fig), toggle(false); end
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
            [~,rootName,extension]=fileparts(roots{r});
            rootData=selection(inRoot,[],'project',false); rootData.path=roots{r};
            rootNode=uitreenode(library,'Text',[rootName extension],'NodeData',rootData);
            setNodeIcon(rootNode,'foldericon.gif'); subjects={}; subjectNodes={};
            for k=1:numel(audit.runs)
                run=audit.runs(k); if runRoots(k)~=r, continue; end
                s=find(strcmp(subjects,run.subjectId),1);
                if isempty(s)
                    subjects{end+1}=run.subjectId; s=numel(subjects);
                    ids=find(strcmp({audit.artifacts.subjectId},run.subjectId)&ismember(1:numel(audit.artifacts),inRoot));
                    subjectNodes{s}=uitreenode(rootNode,'Text',run.subjectId,'NodeData',selection(ids,[],'subject',false));
                    setNodeIcon(subjectNodes{s},'foldericon.gif');
                end
                runNodes{k}=uitreenode(subjectNodes{s},'Text',run.runLabel, ...
                    'NodeData',selection(run.artifactIndices,[],'run',false));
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
                    'NodeData',selection(a,[],'artifact',true)); setNodeIcon(link,'chain.gif');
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
                'NodeData',selection(index,[],'artifact',false));
            nodes{index}=node; setNodeIcon(node,typeIcon(item.type));
        end
    end
    function onSelect()
        if isempty(audit)||isempty(tree.SelectedNodes), return; end
        selected=tree.SelectedNodes(1); data=selected.NodeData; ids=data.indices;
        canonicalButton.Enable=onOff(data.reference);
        if strcmp(data.kind,'artifact')
            item=audit.artifacts(ids); selectedPath=item.path;
            details.Value={item.label;['Type: ' item.type ' | Status: ' item.status]; ...
                ['Subject / run: ' item.subjectId ' / ' item.runLabel];item.path; ...
                ['Manifest: ' item.manifestFile]};
        else
            selectedPath=''; details.Value={selected.Text;sprintf('%d registered artifacts in selection',numel(ids)); ...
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
