function report=nhpulseTestScopedStaleSelection(varargin)
% Scoped stale selection must distinguish copied IDs in different projects.
    p=inputParser; addParameter(p,'screenshotFile','',@(x) ischar(x)||isstring(x)); parse(p,varargin{:});
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    first=fullfile(root,'original'); second=fullfile(root,'copy');
    mf1=makeProject(first); mf2=makeProject(second);
    app=nhpulseStorageInspector(root,'visible','off'); guiCleanup=onCleanup(@() delete(app.Figure));
    project=findNode(app.Tree,'path',first,'kind','project');
    app.Tree.SelectedNodes=project; app.SelectAllStale();
    selected=selectedArtifacts(app);
    assert(numel(selected)==3&&all(strcmp({selected.manifestFile},mf1)));
    a=app.GetAudit(); parent=find(strcmp({a.artifacts.manifestFile},mf1)&strcmp({a.artifacts.artifactId},'parent'));
    app.SelectArtifact(parent); app.SelectAllStale();
    selected=selectedArtifacts(app);
    assert(isequal(sort({selected.artifactId}),{'leaf','parent'})&&all(strcmp({selected.manifestFile},mf1)));
    % Subject/run aliases and stable IDs deliberately match in both projects.
    subject=findNode(app.Tree,'nameRoot',first,'nameKind','subject');
    app.Tree.SelectedNodes=subject; app.SelectAllStale();
    selected=selectedArtifacts(app); assert(numel(selected)==3&&all(strcmp({selected.manifestFile},mf1)));
    a=app.GetAudit();
    parent=find(strcmp({a.artifacts.manifestFile},mf1)&strcmp({a.artifacts.artifactId},'parent'));
    sibling=find(strcmp({a.artifacts.manifestFile},mf2)&strcmp({a.artifacts.artifactId},'sibling'));
    app.SelectArtifacts([parent sibling]); app.SelectAllStale();
    selected=selectedArtifacts(app);
    assert(numel(selected)==3&&nnz(strcmp({selected.manifestFile},mf1))==2&& ...
        nnz(strcmp({selected.manifestFile},mf2))==1);
    app.Tree.SelectedNodes=app.Tree.Children(1); app.SelectAllStale();
    selected=selectedArtifacts(app); assert(numel(selected)==6);
    app.SelectArtifacts([]); app.SelectAllStale(); assert(isempty(app.Tree.SelectedNodes));
    library=fullfile(root,'quarantine'); mkdir(library);
    fid=fopen(fullfile(library,'nhpulse-quarantine.json'),'w'); fprintf(fid,'{"schema":"nhpulse.quarantineLibrary","schemaVersion":1}'); fclose(fid);
    manager=nhpulseQuarantineManager(library,'visible','on'); managerCleanup=onCleanup(@() delete(manager.Figure));
    reused=nhpulseQuarantineManager(library,'visible','off'); assert(reused.Figure==manager.Figure);
    drawnow;
    closeButton=findall(manager.Figure,'Text','Close');
    buttons=[manager.RestoreButton manager.PurgeButton closeButton];
    if ~isempty(p.Results.screenshotFile), exportapp(manager.Figure,char(p.Results.screenshotFile)); end
    for button=buttons
        fprintf('Quarantine button %s position %s; parent %s\n',button.Text,mat2str(button.Position),mat2str(button.Parent.Position));
        assert(button.Position(4)>=32,'Quarantine button text area is clipped.');
    end
    manager.Figure.Position(3:4)=[850 450]; drawnow;
    for button=buttons, assert(button.Position(4)>=32,'Quarantine button height collapsed on resize.'); end
    if ~isempty(p.Results.screenshotFile), exportapp(manager.Figure,char(p.Results.screenshotFile)); end
    report=struct('passed',true);
    disp('Scoped stale selection and quarantine control layout self-test: PASS');
end
function mf=makeProject(root)
    mkdir(root); m=nhpulseCreateManifest(root,'Same run','runId','same','metadata',struct('subjectId','same'));
    ids={'base','parent','leaf','sibling'};
    refs=struct();
    for k=1:numel(ids)
        data=k; file=fullfile(root,[ids{k} '.mat']); save(file,'data');
        args={};
        if k==2||k==4, args={'parents',refs.base}; elseif k==3, args={'parents',refs.parent}; end
        [m,a]=nhpulseRegisterArtifact(m,'extension.data',file,'artifactId',ids{k},'fingerprintMode','sha256',args{:});
        refs.(ids{k})=nhpulseArtifactRef(a);
    end
    paths=nhpulseSaveManifest(m); mf=paths.mat;
    data=99; save(fullfile(root,'parent.mat'),'data'); save(fullfile(root,'sibling.mat'),'data');
end
function result=selectedArtifacts(app)
    a=app.GetAudit(); ids=[];
    for node=reshape(app.Tree.SelectedNodes,1,[]), ids=union(ids,node.NodeData.indices); end
    result=a.artifacts(ids);
end
function result=findNode(parent,key,value,otherKey,otherValue)
    result=[];
    for node=reshape(parent.Children,1,[])
        d=node.NodeData;
        if isfield(d,key)&&isfield(d,otherKey)&&strcmp(d.(key),value)&&strcmp(d.(otherKey),otherValue)
            result=node; return;
        end
        result=findNode(node,key,value,otherKey,otherValue);
        if ~isempty(result), return; end
    end
end
