function report = nhpulseTestDummyGrowthLocations()
% NHPULSETESTDUMMYGROWTHLOCATIONS Use each growth layout's coordinate file.
    folder = tempname;
    mkdir(folder);
    cleanup = onCleanup(@() rmdir(folder,'s'));
    t1 = fullfile(folder,'toy.nii');
    nhpulseWriteSimpleNifti(t1,zeros(12,12,12,'single'),eye(4));
    initialFile = fullfile(folder,'toy_customLocations');
    expandedFile = fullfile(folder,'toy_customLocations_growth01');
    writeLocations(initialFile,2);
    writeLocations(expandedFile,4);
    original = fileread(initialFile);
    layout = struct('t1File',t1,'names',{{'custom1';'custom2'}}, ...
        'customLocationsFile',initialFile);
    first = acsGenerateDummyRoastLeadField(layout,'simulationTag','lf02', ...
        'meshSpacingMm',3,'verbose',false);
    layout.names = {'custom1';'custom2';'custom3';'custom4'};
    layout.customLocationsFile = expandedFile;
    grown = acsGenerateDummyRoastLeadField(layout,'simulationTag','lf04', ...
        'meshSpacingMm',3,'verbose',false);
    assert(strcmp(fileread(grown.candidateLocationsSnapshot),fileread(expandedFile)));
    assert(strcmp(fileread(first.candidateLocationsSnapshot),original));
    assert(strcmp(fileread(initialFile),original),'Initial layout was overwritten.');
    assert(numel(grown.electrodeNames)==4);
    report = struct('passed',true);
    fprintf('Dummy growth coordinate-file checks passed.\n');
end

function writeLocations(file,n)
    fid = fopen(file,'w');
    cleanup = onCleanup(@() fclose(fid));
    for i=1:n
        fprintf(fid,'custom%d %g %g %g\n',i,2+i,4,8);
    end
end
