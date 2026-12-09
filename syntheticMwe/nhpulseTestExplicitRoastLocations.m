function report=nhpulseTestExplicitRoastLocations()
% Check fresh and completed-dummy layouts without running FEM solvers.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    t1=fullfile(root,'toy.nii'); writeText(t1,'fixture');
    locations=fullfile(root,'candidate_locations');
    writeText(locations,sprintf('custom1 1 2 3\ncustom2 4 5 6\n'));
    layout=struct('t1File',t1,'names',{{'custom1';'custom2'}},'customLocationsFile',locations);
    fresh=acsGenerateRoastLeadField(layout,'execute',false,'simulationTag','fresh');
    assert(strcmp(fileread(fresh.candidateLocationsSnapshot),fileread(locations)));
    assert(~isfile(fullfile(root,'toy_customLocations')));
    % A completed cap may have an unrelated active legacy montage beside T1.
    legacy=fullfile(root,'toy_customLocations'); writeText(legacy,'customEEG1 90 91 92');
    old=fileread(legacy);
    switched=acsGenerateRoastLeadField(layout,'execute',false,'simulationTag','fromDummy');
    assert(strcmp(fileread(switched.candidateLocationsSnapshot),fileread(locations)));
    assert(strcmp(fileread(legacy),old),'The selected layout must not overwrite the legacy montage.');
    para=struct('capType','none','customLocationsFile',switched.candidateLocationsSnapshot);
    [para,order]=elecPreproc(t1,layout.names,para);
    assert(isequal(para.indC,[1;2]) && isequal(order,[1;2]));
    % Intercept the solver entry only to verify the explicit snapshot reaches it.
    stub=fullfile(root,'stub'); mkdir(stub);
    writeText(fullfile(stub,'roast.m'),sprintf([ ...
        'function roast(~,~,varargin)\n' ...
        'i=find(strcmpi(varargin(1:2:end),''customLocationsFile''),1);\n' ...
        'assert(~isempty(i)); path=varargin{2*i}; assert(isfile(path));\n' ...
        'assert(contains(fileread(path),''custom1 1 2 3''));\n' ...
        'error(''explicitLocations:ReachedRoast'',''Reached ROAST with selected coordinates.'');\nend\n']));
    previous=path; pathCleanup=onCleanup(@() path(previous)); addpath(stub,'-begin');
    previousFolder=pwd; folderCleanup=onCleanup(@() cd(previousFolder)); cd(root);
    try
        acsGenerateRoastLeadField(layout,'simulationTag','dispatch');
        error('test:ExpectedStop','ROAST entry was not reached.');
    catch ME
        assert(strcmp(ME.identifier,'explicitLocations:ReachedRoast'),ME.message);
    end
    assert(strcmp(fileread(legacy),old));
    clear folderCleanup pathCleanup;
    report=struct('passed',true);
    disp('Explicit ROAST locations passed: fresh project, existing montage, preprocessing, and engine dispatch.');
end
function writeText(file,text)
    f=fopen(file,'w'); guard=onCleanup(@() fclose(f)); fprintf(f,'%s',text);
end
