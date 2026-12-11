function report=nhpulseTestProjectDuplication(varargin)
% Tiny editable-project clone/navigation fixture; no segmentation or solver.
    p=inputParser; addParameter(p,'testGui',true,@(x) islogical(x)&&isscalar(x)); parse(p,varargin{:});
    folder=tempname; mkdir(folder); cleanup=onCleanup(@() removeFixture(folder));
    source=fullfile(folder,'source'); external=fullfile(folder,'raw'); mkdir(source); mkdir(external);
    t1=fullfile(external,'T1.nii'); writeBytes(t1,0:255);
    writeBytes(fullfile(external,'not-referenced.bin'),1:10);
    TRskin=triangulation([1 2 3;1 4 2;2 4 3;3 4 1],[0 0 0;1 0 0;0 1 0;0 0 1]);
    skin=fullfile(source,'skin.mat'); save(skin,'TRskin');
    coords=fullfile(source,'coords.txt'); writeBytes(coords,uint8('custom1 1 2 3'));
    footprintPoly=subtract(polyshape([0 4 4 0],[0 0 4 4]),polyshape([1 2 2 1],[1 1 2 2]));
    keepout=fullfile(source,'headpostKeepout.mat'); save(keepout,'footprintPoly');
    inpolyhedronFile=which('inpolyhedron'); assert(~isempty(inpolyhedronFile));
    out=struct('t1File',t1,'skinCacheFile',skin,'customLocationsFile',coords, ...
        'outputDir',fullfile(source,'manufacturing'),'names',{{'custom1'}}, ...
        'command',['roast(''' fullfile(source,'skin.mat') ''')'], ...
        'footprintPoly',footprintPoly,'headpostKeepoutFile',keepout, ...
        'inpolyhedronPath',inpolyhedronFile,'utilitySourceFile',inpolyhedronFile);
    layout=fullfile(source,'layout.mat'); save(layout,'out');
    A_all=single(reshape(1:40,10,4)); save(fullfile(source,'leadfield.mat'),'A_all','-v7.3');
    m=nhpulseCreateManifest(source,'Accepted cap','runId','run-a','metadata',struct('subjectId','Animal A'));
    [m,a]=nhpulseRegisterArtifact(m,'nhpulse.anatomy',t1,'artifactId','anatomy');
    [m,s]=nhpulseRegisterArtifact(m,'nhpulse.scalpModel',skin,'artifactId','scalp','parents',nhpulseArtifactRef(a));
    [m,~]=nhpulseRegisterArtifact(m,'nhpulse.candidateLayout',layout,'artifactId','layout','parents',nhpulseArtifactRef(s));
    files=nhpulseSaveManifest(m);
    session=nhpulseAppSession('load',source);
    session.selection=struct('runId','run-a','subject','Animal A','manifestFile',files.mat,'workflowKey','candidates');
    session.runSettings=struct('runId','run-a','manifestFile',files.mat, ...
        'stageConfigs',struct('modeling',struct('mode','dummy','engineOptions',struct('outputDir',source))), ...
        'stagePresets',struct());
    nhpulseAppSession('save',source,session);
    nhpulseDisplayNames('set',source,'project','project','A human-readable cap');
    nhpulseDisplayNames('set',source,'artifact','run-a:layout','Accepted montage');
    before=snapshot(source); beforeExternal=snapshot(external);
    destination=fullfile(folder,'copy');
    plan=nhpulsePlanProjectDuplicate(source,destination,'displayName','Second target');
    assert(isempty(plan.blockedReasons),strjoin(plan.blockedReasons,newline));
    assert(~isfolder(destination)&&isequal(snapshot(source),before));
    assert(~any(contains({plan.files.source},'not-referenced')));
    assert(~any(strcmp({plan.files.source},inpolyhedronFile)),'Bundled software was copied as subject data.');
    assert(any(strcmp({plan.sharedReferences.path},inpolyhedronFile)));
    result=nhpulseDuplicateProject(plan); assert(result.verified);
    mf=nhpulseLoadManifest(result.manifestFiles{1}); check=nhpulseCheckManifest(mf,'verifyContent',true,'verbose',false); assert(check.passed);
    assert(strcmp(mf.projectRoot,destination));
    duplicate=load(fullfile(destination,'layout.mat'),'out'); duplicate=duplicate.out;
    assert(startsWith(duplicate.t1File,destination)&&isfile(duplicate.t1File));
    assert(strcmp(duplicate.skinCacheFile,fullfile(destination,'skin.mat')));
    assert(strcmp(duplicate.customLocationsFile,fullfile(destination,'coords.txt')));
    assert(strcmp(duplicate.outputDir,fullfile(destination,'manufacturing')));
    assert(contains(duplicate.command,destination)&&~contains(duplicate.command,source));
    assert(strcmp(duplicate.inpolyhedronPath,inpolyhedronFile)&&strcmp(duplicate.utilitySourceFile,inpolyhedronFile));
    copiedGeometry=load(fullfile(destination,'headpostKeepout.mat'),'footprintPoly');
    assert(isequaln(copiedGeometry.footprintPoly.Vertices,footprintPoly.Vertices));
    assert(isequaln(duplicate.footprintPoly.Vertices,footprintPoly.Vertices));
    assert(copiedGeometry.footprintPoly.NumHoles==1&&area(copiedGeometry.footprintPoly)==area(footprintPoly));
    matrix=load(fullfile(destination,'leadfield.mat'),'A_all'); assert(isequal(matrix.A_all,A_all));
    saved=nhpulseAppSession('load',destination); assert(startsWith(saved.runSettings.manifestFile,destination));
    assert(strcmp(saved.runSettings.stageConfigs.modeling.engineOptions.outputDir,destination));
    assert(strcmp(nhpulseDisplayNames('get',destination,'project','project'),'Second target'));
    assert(strcmp(nhpulseDisplayNames('get',destination,'artifact','run-a:layout'),'Accepted montage'));
    assert(isequal(snapshot(source),before)&&isequal(snapshot(external),beforeExternal));
    nhpulseDisplayNames('set',source,'project','project','Renamed original');
    audited=nhpulseAuditStorage({source,destination},'verbose',false);
    assert(isequal(audited.rootLabels,{'Renamed original','Second target'}), ...
        'Independent project display names were conflated during a library scan.');
    nhpulseDisplayNames('set',source,'project','project','A human-readable cap');
    if p.Results.testGui
        localExtra=fullfile(destination,'copy-only-test.bin'); writeBytes(localExtra,1:7);
        library=nhpulseStorageInspector(folder,'visible','off');
        libraryCleanup=onCleanup(@() delete(library.Figure));
        childNodes=library.Tree.Children(1).Children(1).Children;
        texts={childNodes.Text};
        copyNode=find(startsWith(texts,'Second target [copy]'),1);
        assert(~isempty(copyNode),'Aggregate library hid the duplicate project name.');
        library.Tree.SelectedNodes=childNodes(copyNode);
        openedTarget=library.GetOpenTarget();
        assert(strcmp(openedTarget.projectRoot,destination));
        copyBackup=library.PlanBackup(tempname);
        assert(strcmp(copyBackup.scope,'roots'));
        assert(any(strcmp({copyBackup.files.source},localExtra)), ...
            'Backing up a nested project omitted its unregistered local files.');
        assert(~any(startsWith({copyBackup.files.source},[source filesep])), ...
            'Backing up the duplicate included its sibling original.');
        clear libraryCleanup;
    end
    project=nhpulseOpenProject(folder,'verifyContent',true,'discoverLegacy',false,'verbose',false);
    assert(numel(project.runs)==2&&isempty(project.issues),'Different project namespaces were treated as duplicate artifact IDs.');
    reject(@() nhpulseDuplicateProject(plan),'nhpulseDuplicateProject:UnsafeDestination');
    reject(@() nhpulsePlanProjectDuplicate(source,fullfile(source,'nested')),'nhpulsePlanProjectDuplicate:UnsafeDestination');
    cancelPlan=nhpulsePlanProjectDuplicate(source,fullfile(folder,'cancelled'));
    reject(@() nhpulseDuplicateProject(cancelPlan,'progressFcn',@cancelCopy),'nhpulseDuplicateProject:Incomplete');
    assert(~isfolder(cancelPlan.destination));
    project=nhpulseOpenProject(folder,'verifyContent',false,'discoverLegacy',false,'verbose',false);
    assert(numel(project.runs)==2,'Incomplete duplicates were indexed as working runs.');
    callback=@sin; save(fullfile(source,'callback.mat'),'callback');
    unsupported=nhpulsePlanProjectDuplicate(source,fullfile(folder,'unsupported'));
    assert(~isempty(unsupported.blockedReasons)); delete(fullfile(source,'callback.mat'));
    stale=out; stale.payload=17; out=stale; save(layout,'out');
    stalePlan=nhpulsePlanProjectDuplicate(source,fullfile(folder,'stale'));
    reject(@() nhpulseDuplicateProject(stalePlan),'nhpulseDuplicateProject:Incomplete');
    out=rmfield(stale,'payload'); save(layout,'out');
    % Source fixture is deliberately re-recorded after the stale-file test.
    nhpulseRecordArtifact(source,'run-a','layout','nhpulse.candidateLayout',layout,'parentKeys',{'scalp'});
    if p.Results.testGui
        shell=nhpulseApp(source,'visible','off','persistSession',false,'discoverLegacy','never');
        shellCleanup=onCleanup(@() delete(shell.Figure));
        shell.StorageInspectorMenu.MenuSelectedFcn([],[]); inspector=getappdata(shell.Figure,'nhpulseStorageInspector');
        inspectorCleanup=onCleanup(@() delete(inspector.Figure));
        shell.StorageInspectorMenu.MenuSelectedFcn([],[]);
        reused=getappdata(shell.Figure,'nhpulseStorageInspector');
        assert(reused.Figure==inspector.Figure,'Repeated menu selection created another inspector.');
        audit=inspector.GetAudit(); index=find(strcmp({audit.artifacts.artifactId},'layout'));
        inspector.SelectArtifact(index); target=inspector.GetOpenTarget();
        assert(strcmp(target.projectRoot,source)&&strcmp(target.runId,'run-a')&&strcmp(target.artifactId,'layout'));
        opened=inspector.OpenInApp(); assert(opened.Figure==shell.Figure);
        selectedContext=shell.GetContext(); assert(strcmp(selectedContext.manifestFile,files.mat));
        shell.OpenProject(destination,'runId','run-a','manifestFile',result.manifestFiles{1},'artifactId','layout');
        context=shell.GetContext(); assert(strcmp(context.projectRoot,destination));
        assert(strcmp(shell.ArtifactTable.Data.Label{end},'Accepted montage'));
        [~,preview]=nhpulseProjectDuplicatePreview(plan,'visible','off','wait',false);
        assert(strcmp(preview.AcceptButton.Enable,'on')&&strcmp(preview.Figure.WindowStyle,'normal')); delete(preview.Figure);
        [~,preview]=nhpulseProjectDuplicatePreview(unsupported,'visible','off','wait',false);
        assert(strcmp(preview.AcceptButton.Enable,'off'));
        assert(preview.Tabs.SelectedTab==preview.BlockerTab);
        assert(contains(preview.StatusLabel.Text,'Cannot duplicate'));
        assert(any(contains(preview.BlockerArea.Value,'callback')));
        assert(strcmp(preview.Figure.WindowStyle,'normal')); delete(preview.Figure);
        clear inspectorCleanup shellCleanup;
    end
    % Editing/re-registering a copy changes only the copy's artifact records.
    originalState=snapshot(source); duplicate.newSetting=99; out=duplicate;
    save(fullfile(destination,'layout.mat'),'out');
    nhpulseRecordArtifact(destination,'run-a','layout','nhpulse.candidateLayout',fullfile(destination,'layout.mat'),'parentKeys',{'scalp'});
    assert(isequal(snapshot(source),originalState));
    checked=nhpulseCheckManifest(result.manifestFiles{1},'verifyContent',true,'verbose',false); assert(checked.passed);
    report=struct('passed',true,'guiTested',p.Results.testGui,'independentPaths',true,'sourcePreserved',true);
    fprintf('NHPulse project duplication/navigation self-test: PASS\n');
end
function cancelCopy(event)
    if strcmp(event.phase,'copy')&&event.bytesDone>0, error('nhpulseTestProjectDuplication:Cancel','Cancel test'); end
end
function reject(call,id)
    caught=false;
    try, call(); catch err, caught=strcmp(err.identifier,id); if ~caught, rethrow(err); end; end
    assert(caught,['Expected ' id]);
end
function values=snapshot(folder)
    files=dir(fullfile(folder,'**','*')); files=files(~[files.isdir]); values=cell(numel(files),3);
    for k=1:numel(files)
        path=fullfile(files(k).folder,files(k).name); fid=fopen(path,'rb'); cleanup=onCleanup(@() fclose(fid));
        values(k,:)={path,files(k).datenum,fread(fid,Inf,'*uint8')}; clear cleanup;
    end
    values=sortrows(values,1);
end
function writeBytes(file,bytes)
    fid=fopen(file,'wb'); assert(fid>=0); cleanup=onCleanup(@() fclose(fid)); fwrite(fid,uint8(bytes),'uint8');
end
function removeFixture(folder)
    if startsWith(folder,tempdir)&&isfolder(folder), rmdir(folder,'s'); end
end
