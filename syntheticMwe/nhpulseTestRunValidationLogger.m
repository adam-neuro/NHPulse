function report=nhpulseTestRunValidationLogger()
% File-level manifest fixtures test recording/selection, not FEM or mesh quality.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    context=fixture(fullfile(root,'tes'),'dummy');
    doc=fullfile(root,'validation.md'); writeText(doc,'Validation fixtures.');
    recorded=nhpulseLogValidation(context,'validationFile',doc);
    assert(strcmp(recorded.leadFieldMode,'dummy'));
    app=nhpulseApp(context.projectRoot,'visible','off','persistSession',false,'discoverLegacy','never');
    windowCleanup=onCleanup(@() close(app.Figure));
    app.SetStageSettings('modeling',struct('mode','roast'));
    recorded=nhpulseLogValidation('validationFile',doc,'notes','App-only fixture.');
    assert(strcmp(recorded.leadFieldMode,'dummy'),'Use the saved solve, not an unsolved UI setting.');
    assert(~contains(fileread(doc),root),'Local paths must not leak into the document.');
    before=fileread(doc);
    expect(@() nhpulseLogValidation(context,'leadFieldMode','roast','validationFile',doc), ...
        'nhpulseLogValidation:ModeMismatch');
    assert(strcmp(before,fileread(doc)));
    clear windowCleanup;
    direct=nhpulseLogValidation(context.projectRoot,'runId',context.runId,'validationFile',doc);
    assert(strcmp(direct.runId,context.runId));
    % Irrelevant old attempts must not block verification of the accepted cap.
    old=fullfile(context.projectRoot,'unused.mat'); out=struct('unused',1); save(old,'out');
    nhpulseRecordArtifact(context.projectRoot,context.runId,'old-attempt','nhpulse.workflowConfiguration',old);
    out.unused=2; save(old,'out'); nhpulseVerifyRun(context,'verbose',false);
    eeg=fixture(fullfile(root,'eeg'),'none');
    record=nhpulseLogValidation(eeg,'validationFile',doc);
    assert(strcmp(record.leadFieldMode,'none'));
    % Stale inputs to the accepted manufacturing design must fail before append.
    before=fileread(doc); writeText(fullfile(context.projectRoot,'skin.mat'),'changed');
    expect(@() nhpulseLogValidation(context,'validationFile',doc),'nhpulseVerifyRun:ArtifactNotCurrent');
    assert(strcmp(before,fileread(doc)));
    report=struct('passed',true);
    fprintf('Manifest validation logger passed: no-argument app selection, inferred mode, optional branches, and stale-input rejection.\n');
end

function context=fixture(root,mode)
    mkdir(root); context=nhpulseCreateProjectContext(root,'validation', ...
        'metadata',struct('subjectId','fixtureSubject'));
    file=fullfile(root,'head.nii'); writeText(file,'fixture');
    record('anatomy','nhpulse.anatomy',file,{});
    file=fullfile(root,'labels.nii'); writeText(file,'fixture');
    record('segmentation','nhpulse.segmentation',file,{'anatomy'});
    TRskin=[]; file=fullfile(root,'skin.mat'); save(file,'TRskin');
    record('printable-scalp','nhpulse.scalpModel',file,{'segmentation'});
    if ~strcmp(mode,'none')
        out=struct('targetVoxel',[1 1 1]); file=fullfile(root,'target.mat'); save(file,'out');
        record('stimulation-target','nhpulse.target',file,{'anatomy','segmentation'});
        out=struct('names',{{'custom1';'custom2'}}); file=fullfile(root,'candidate.mat'); save(file,'out');
        record('candidate-layout','nhpulse.candidateLayout',file,{'printable-scalp'});
        out=struct('t1File',fullfile(root,'head.nii'),'simulationTag','solve');
        file=fullfile(root,'request.mat'); save(file,'out');
        record('final-lead-field','nhpulse.leadField',file,{'candidate-layout','segmentation'}, ...
            'metadata',struct('mode',mode));
        A_all=0; save(fullfile(root,'head_solve_roastResult.mat'),'A_all');
        opt=struct('dummy',strcmp(mode,'dummy')); save(fullfile(root,'head_solve_roastOptions.mat'),'opt');
        node=[]; elem=[]; save(fullfile(root,'head_solve.mat'),'node','elem');
        out=struct('selectedNames',{{'custom1';'custom2'}},'selectedCurrentsMa',[1;-1]);
        file=fullfile(root,'montage.mat'); save(file,'out');
        record('optimized-montage','nhpulse.optimizedMontage',file,{'final-lead-field','stimulation-target','candidate-layout'});
        parents={'printable-scalp','optimized-montage'};
    else
        parents={'printable-scalp','segmentation'};
    end
    out=struct('names',{{'custom1';'custom2'}}); file=fullfile(root,'combined.mat'); save(file,'out');
    if strcmp(mode,'none'), out.siteRoles={'EEG';'EEG'}; save(file,'out'); end
    record('combined-layout','nhpulse.combinedLayout',file,parents);
    out=struct('fixture',true); file=fullfile(root,'cap.mat'); save(file,'out');
    record('manufacturing-design','nhpulse.manufacturingGeometry',file,{'combined-layout','printable-scalp'});
    for material={'tpe','pla'}
        file=fullfile(root,[material{1} '.stl']); writeText(file,'fixture');
        record([material{1} '-stl'],'nhpulse.manufacturingStl',file,{'manufacturing-design'});
    end
    % Guided project setup imports anatomy with generated IDs and stable keys.
    manifest=nhpulseLoadManifest(context.manifestFile);
    for key={'anatomy','segmentation'}
        index=find(strcmp({manifest.artifacts.artifactId},key{1}),1);
        replacement=['imported-' key{1}];
        manifest.artifacts(index).artifactId=replacement;
        for a=1:numel(manifest.artifacts)
            for b=1:numel(manifest.artifacts(a).parents)
                if strcmp(manifest.artifacts(a).parents(b).artifactId,key{1})
                    manifest.artifacts(a).parents(b).artifactId=replacement;
                end
            end
        end
    end
    nhpulseSaveManifest(manifest,context.manifestFile);
    function record(key,type,file,parents,varargin)
        nhpulseRecordArtifact(root,context.runId,key,type,file, ...
            'runMetadata',context.metadata,'parentKeys',parents,varargin{:});
    end
end
function expect(callback,id)
    try, callback(); error('validationTest:ExpectedFailure','Expected rejection.');
    catch err, assert(strcmp(err.identifier,id),'Expected %s, got %s: %s',id,err.identifier,err.message); end
end
function writeText(file,value)
    fid=fopen(file,'w'); cleanup=onCleanup(@() fclose(fid)); fprintf(fid,'%s',value);
end
