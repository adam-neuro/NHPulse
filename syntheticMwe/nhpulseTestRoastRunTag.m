function report=nhpulseTestRoastRunTag()
% Mock the ROAST boundary to test actual-tag routing without running FEM.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    t1=fullfile(root,'toy.nii'); writeText(t1,'fixture');
    seg=fullfile(root,'labels.nii'); writeText(seg,'fixture');
    locations=fullfile(root,'locations'); writeText(locations,sprintf('custom1 1 2 3\ncustom2 4 5 6\n'));
    out=struct('t1File',t1,'names',{{'custom1';'custom2'}},'customLocationsFile',locations);
    layoutFile=fullfile(root,'layout.mat'); save(layoutFile,'out');
    context=nhpulseCreateProjectContext(root,'tag-test');
    nhpulseRecordArtifact(root,context.runId,'anatomy','nhpulse.anatomy',t1);
    nhpulseRecordArtifact(root,context.runId,'segmentation','nhpulse.segmentation',seg,'parentKeys',{'anatomy'});
    nhpulseRecordArtifact(root,context.runId,'layout','nhpulse.candidateLayout',layoutFile,'parentKeys',{'segmentation'});
    stub=fullfile(root,'stub'); mkdir(stub);
    writeText(fullfile(stub,'roast.m'),sprintf([ ...
        'function runInfo=roast(subj,~,varargin)\n' ...
        '[folder,stem]=fileparts(subj); S=load(fullfile(folder,''control.mat''));\n' ...
        'tag=S.actualTag; prefix=fullfile(folder,[stem ''_'' tag]);\n' ...
        'if S.writeProducts\n' ...
        'A_all=zeros(1,3,1); save([prefix ''_roastResult.mat''],''A_all'');\n' ...
        'opt=struct(); save([prefix ''_roastOptions.mat''],''opt'');\n' ...
        'node=zeros(4,3); elem=[1 2 3 4 1]; save([prefix ''.mat''],''node'',''elem'');\n' ...
        'end\nrunInfo=struct(''simulationTag'',tag);\nend\n']));
    previousPath=path; pathCleanup=onCleanup(@() path(previousPath)); addpath(stub,'-begin');
    previousFolder=pwd; folderCleanup=onCleanup(@() cd(previousFolder)); cd(root); clear roast;
    actualTag='cached'; writeProducts=true; save(fullfile(root,'control.mat'),'actualTag','writeProducts');
    result=nhpulseServiceGenerateLeadField(context,struct('layout','layout','segmentation','segmentation'), ...
        struct('mode','roast','simulationTag','requested','engineOptions',struct('electrodeModel','roastDefault')));
    assert(strcmp(result.result.simulationTag,'cached'));
    assert(strcmp(result.artifacts.leadField.artifact.metadata.simulationTag,'cached'));
    assert(strcmp(result.artifacts.leadField.artifact.metadata.requestedSimulationTag,'requested'));
    assert(~isfile(fullfile(root,'toy_requested_roastResult.mat')));
    actualTag='unfinished'; writeProducts=false; save(fullfile(root,'control.mat'),'actualTag','writeProducts');
    rejected=false;
    try
        nhpulseServiceGenerateLeadField(context,struct('layout','layout','segmentation','segmentation'), ...
            struct('mode','roast','simulationTag','incomplete','artifactKey','incomplete-lf'));
    catch err
        if ~strcmp(err.identifier,'acsGenerateRoastLeadField:IncompleteProducts'), rethrow(err); end
        rejected=true;
    end
    assert(rejected);
    manifest=nhpulseLoadManifest(context.manifestFile);
    assert(~any(strcmp({manifest.artifacts.artifactId},'incomplete-lf')));
    clear roast; clear folderCleanup pathCleanup;
    report=struct('passed',true);
    fprintf('ROAST actual-tag dispatch and incomplete-product rejection passed (mock engine).\n');
end

function writeText(file,value)
    fid=fopen(file,'w'); guard=onCleanup(@() fclose(fid)); fprintf(fid,'%s',value);
end
