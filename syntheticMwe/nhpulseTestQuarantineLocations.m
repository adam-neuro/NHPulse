function report=nhpulseTestQuarantineLocations()
% Nested/overlapping indexed roots must not invalidate auto destinations.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    project=fullfile(root,'project'); mkdir(project);
    data=1; file=fullfile(project,'data.mat'); save(file,'data');
    m=nhpulseCreateManifest(project,'Location fixture','runId','test');
    m=nhpulseRegisterArtifact(m,'extension.data',file,'artifactId','data'); nhpulseSaveManifest(m);
    audit=nhpulseAuditStorage({project,root},'verbose',false);
    plan=nhpulsePlanCleanup(audit,'scope','projects','projectRoots',{project});
    assert(isempty(plan.blockedReasons));
    assert(~inside(plan.quarantineRoot,root)&&~inside(root,plan.quarantineRoot));
    assert(isfile(file)&&isfolder(project),'Preview changed the original data.');
    % A bad explicit destination is rejected BEFORE visiting report files.
    called=false;
    try
        nhpulsePlanCleanup(audit,'indices',1,'quarantineRoot',fullfile(root,'.nhpulse-quarantine'), ...
            'progressFcn',@progress);
        error('nhpulseTestQuarantineLocations:MissingError','Unsafe explicit destination was accepted.');
    catch err
        assert(strcmp(err.identifier,'nhpulseCleanup:UnsafeQuarantine'));
    end
    assert(~called,'Destination validation ran after the expensive reference scan.');
    app=nhpulseStorageInspector({project,root},'visible','off'); guiCleanup=onCleanup(@() delete(app.Figure));
    app.SelectArtifact(1);
    leaf=app.PlanCleanup();
    assert(~inside(leaf.quarantineRoot,root)&&~inside(root,leaf.quarantineRoot));
    report=struct('passed',true); disp('Adaptive quarantine location and early validation self-test: PASS');
    function progress(~), called=true; end
end
function value=inside(path,root)
    path=lower(strrep(path,'\','/')); root=lower(strrep(root,'\','/'));
    value=strcmp(path,root)||startsWith(path,[root '/']);
end
