function report = nhpulseTestValidationLogger()
% NHPULSETESTVALIDATIONLOGGER Test append behavior using file-level fixtures.
% These fixture files exercise the recorder, not scientific correctness.
    folder = tempname;
    mkdir(folder);
    cleanup = onCleanup(@() rmdir(folder,'s'));
    doc = fullfile(folder,'validation.md');
    writeText(doc,'Existing validation notes.');
    try
        nhpulseLogValidation(folder,'leadFieldMode','dummy','validationFile',doc);
        error('nhpulseTestValidationLogger:ExpectedFailure','Missing products were accepted.');
    catch ME
        assert(strcmp(ME.identifier,'nhpulseVerifySyntheticWalkthrough:MissingProducts'));
    end
    assert(strcmp(fileread(doc),'Existing validation notes.'));
    id = 'nhpulseSyntheticDemo';
    for suffix = {'_T1.nii','_T1_T1orT2_SPM_masks.nii','_syntheticReport.json'}
        writeText(fullfile(folder,[id suffix{1}]),'fixture');
    end
    fixture = struct('TRstableHead',[],'TRskin',[],'targetSelection',[]);
    suffixes = {'_roastScalpSkinMesh.mat','_printerBedSkinMesh.mat', ...
        '_printerBedEarExclusions.mat','_headpostPlacement.mat', ...
        '_headpostKeepout.mat','_demoTargetVoxel.mat', ...
        '_customLocations_report.mat','_tesEeg_customLocations_report.mat'};
    for i=1:numel(suffixes)
        save(fullfile(folder,[id suffixes{i}]),'-struct','fixture');
    end
    mkdir(fullfile(folder,'fitChecks'));
    mkdir(fullfile(folder,'manufacturing'));
    writeText(fullfile(folder,'fitChecks','fit.stl'),'fixture');
    for name = {'cap_velcroAnchors.mat','cap_report.mat','cap_tpe.stl','cap_pla.stl'}
        writeText(fullfile(folder,'manufacturing',name{1}),'fixture');
    end
    a = nhpulseLogValidation(folder,'leadFieldMode','dummy', ...
        'validationFile',doc,'notes','Recorder fixture test.');
    before = fileread(doc);
    nhpulseLogValidation(folder,'leadFieldMode','dummy','validationFile',doc);
    after = fileread(doc);
    assert(startsWith(after,before),'Existing validation records were overwritten.');
    assert(numel(strfind(after,'## Recorded Walkthrough Validations'))==1);
    assert(~contains(after,folder),'A local output path leaked into the document.');
    assert(contains(after,a.matlabRelease) && contains(after,'Recorder fixture test.'));
    report = struct('passed',true);
    fprintf('Validation logger checks passed.\n');
end

function writeText(file,content)
    fid = fopen(file,'w');
    cleanup = onCleanup(@() fclose(fid));
    fprintf(fid,'%s',content);
end
