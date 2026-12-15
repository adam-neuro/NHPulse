function output = nhpulseServiceRunCandidateGrowth(context, inputs, config)
% NHPULSESERVICERUNCANDIDATEGROWTH Grow, solve, and optimize with checkpoints.
% inputs: layout, segmentation, target; optional anatomicalExclusion, leadField.
% config: rounds (2), nNew (2), modeling (stage modeling settings), force (false).
% Each round has independent artifacts. Repeating the same request resumes it;
% force=true starts a new history without overwriting earlier round products.
    if nargin < 3, config=struct(); end
    nhpulseServiceInternal('validateContext',context);
    rounds=setting(config,'rounds',2); nNew=setting(config,'nNew',2);
    validateattributes(rounds,{'numeric'},{'scalar','integer','positive','finite'});
    validateattributes(nNew,{'numeric'},{'scalar','integer','positive','finite'});
    model=nhpulseResolveStageSettings('modeling','overrides',setting(config,'modeling',struct()));
    model.force=false;
    parents={}; requestInputs=struct();
    for name={'layout','segmentation','target','anatomicalExclusion'}
        field=name{1};
        if strcmp(field,'anatomicalExclusion') && (~isfield(inputs,field) || isempty(inputs.(field))), continue; end
        if ~isfield(inputs,field) || isempty(inputs.(field))
            error('nhpulseServiceRunCandidateGrowth:MissingInput','inputs.%s is required.',field);
        end
        types=struct('layout','nhpulse.candidateLayout','segmentation','nhpulse.segmentation', ...
            'target','nhpulse.target','anatomicalExclusion','nhpulse.exclusion');
        handle=nhpulseResolveArtifact(context,inputs.(field),'expectedType',types.(field));
        inputs.(field)=handle; parents{end+1}=handle.artifactKey; %#ok<AGROW>
        requestInputs.(field)=struct('key',handle.artifactKey, ...
            'fingerprint',handle.artifact.contentFingerprint);
    end
    if strcmp(inputs.layout.artifactKey,'final-candidate-layout')
        error('nhpulseServiceRunCandidateGrowth:MutableStartingLayout', ...
            'Start growth from candidate-layout or a round-specific layout, not the published final-candidate-layout.');
    end
    nhpulseValidateModelingRequest(nhpulseServiceInternal('loadValue',inputs.layout),model);
    settings=config;
    settings.force=false; settings.modeling=model;
    request=struct('inputs',requestInputs,'settings',settings);
    checkpoint=nhpulseServiceInternal('outputPath',context,'growth','checkpoint.mat');
    state=[];
    if isfile(checkpoint) && ~setting(config,'force',false)
        saved=load(checkpoint,'state');
        if isequaln(saved.state.request,request), state=saved.state; end
    end
    if isempty(state)
        [~,token]=fileparts(tempname); token=['g' token(end-9:end)];
        state=struct('request',request,'token',token,'complete',false, ...
            'rounds',{{struct('layout',inputs.layout.artifactKey,'leadField','','montage','')}});
        saveCheckpoint(checkpoint,state);
    end
    acsReportOperationProgress(['Candidate growth checkpoints: ' checkpoint]);
    lfOptions=setting(model,'leadFieldOptions',struct());
    if strcmpi(model.mode,'roast')
        electrodeModel=model.electrodeModel;
        synthetic=(isfield(context.metadata,'configurationPreset') && ...
            startsWith(lower(char(context.metadata.configurationPreset)),'synthetic')) || ...
            (isfield(context.metadata,'workflow') && contains(lower(char(context.metadata.workflow)),'synthetic'));
        if strcmpi(electrodeModel,'auto') && synthetic, electrodeModel='syntheticDemo'; end
        if ~isfield(lfOptions,'electrodeModel'), lfOptions.electrodeModel=electrodeModel; end
    end
    for r=0:rounds
        entry=state.rounds{r+1};
        prefix=sprintf('%s-r%d',state.token,r);
        acsReportOperationProgress(sprintf('Candidate growth: solve/optimize round %d of %d (%s).',r,rounds,model.mode));
        layout=nhpulseResolveArtifact(context,entry.layout,'expectedType','nhpulse.candidateLayout');
        repair=false;
        if ~isempty(entry.leadField)
            savedLf=nhpulseResolveArtifact(context,entry.leadField);
            if ~nhpulseLeadFieldProductsAvailable(nhpulseServiceInternal('loadValue',savedLf))
                if ~isempty(entry.montage)
                    error('nhpulseServiceRunCandidateGrowth:MissingCompletedProducts', ...
                        'A previously optimized round has lost solver files. Enable Recompute output to start a new growth history.');
                end
                acsReportOperationProgress('Repairing an incomplete saved lead-field request before resuming optimization.');
                entry.leadField=''; repair=true;
            end
        end
        if isempty(entry.leadField)
            reused=[];
            if r==0 && isfield(inputs,'leadField') && ~isempty(inputs.leadField)
                candidate=nhpulseResolveArtifact(context,inputs.leadField,'expectedType','nhpulse.leadField');
                metadata=candidate.artifact.metadata;
                if any(strcmp({candidate.artifact.parents.artifactId},layout.artifactKey)) && ...
                        any(strcmp({candidate.artifact.parents.artifactId},inputs.segmentation.artifactKey)) && ...
                        isfield(metadata,'mode') && strcmpi(metadata.mode,model.mode) && ...
                        isfield(metadata,'engineOptions') && isequaln(metadata.engineOptions, ...
                        nhpulseServiceInternal('options',lfOptions))
                    if nhpulseLeadFieldProductsAvailable(nhpulseServiceInternal('loadValue',candidate))
                        reused=candidate;
                    end
                end
            end
            if isempty(reused)
                acsReportOperationProgress(sprintf('Growth round %d: generating %s lead field. External solves may take several minutes.',r,model.mode));
                lfConfig=struct('mode',model.mode,'artifactKey',[prefix '-lf'], ...
                    'simulationTag',[prefix '_lf'],'engineOptions',lfOptions,'force',false);
                if repair
                    [~,retry]=fileparts(tempname);
                    lfConfig.simulationTag=[prefix '_lf_' retry(end-5:end)];
                end
                solved=nhpulseServiceGenerateLeadField(context, ...
                    struct('layout',layout,'segmentation',inputs.segmentation),lfConfig);
                lf=solved.artifacts.leadField;
            else
                [~,lf]=nhpulseServiceInternal('record',context,[prefix '-lf'],'nhpulse.leadField', ...
                    snapshot(context,state.token,[prefix '_lf.mat'],reused.path), ...
                    'parentKeys',{inputs.segmentation.artifactKey,layout.artifactKey}, ...
                    'parentRoles',{'electricalSegmentation','candidateLayout'},'metadata',reused.artifact.metadata);
            end
            entry.leadField=lf.artifactKey; state.rounds{r+1}=entry;
            saveCheckpoint(checkpoint,state);
        end
        lf=nhpulseResolveArtifact(context,entry.leadField);
        if isempty(entry.montage)
            opt=model; opt.artifactKey=[prefix '-opt']; opt.targetingTag=[prefix '_opt'];
            opt.leadFieldMode=model.mode;
            opt.showFigures=setting(config,'showFigures',true);
            opt.saveFigures=setting(config,'saveFigures',true);
            optimized=nhpulseServiceOptimizeMontage(context, ...
                struct('layout',layout,'leadField',lf,'target',inputs.target),opt);
            entry.montage=optimized.artifacts.montage.artifactKey;
            state.rounds{r+1}=entry; saveCheckpoint(checkpoint,state);
        end
        montage=nhpulseResolveArtifact(context,entry.montage);
        if r<rounds && numel(state.rounds)<r+2
            acsReportOperationProgress(sprintf('Growth round %d/%d: proposing %d additional candidates.',r+1,rounds,nNew));
            grow=struct('nNew',nNew,'acquisitionMode',setting(config,'acquisitionMode','ucb'), ...
                'ucbBeta',setting(config,'ucbBeta',1),'force',true, ...
                'verbose',setting(config,'verbose',true), ...
                'showFigures',setting(config,'showFigures',true), ...
                'saveFigures',setting(config,'saveFigures',true));
            grow.artifactKey=sprintf('%s-r%d-layout',state.token,r+1);
            grow.outputFile=nhpulseServiceInternal('outputPath',context,'growth', ...
                fullfile(state.token,sprintf('r%d_customLocations',r+1)));
            folder=fileparts(grow.outputFile); if ~isfolder(folder), mkdir(folder); end
            grow.engineOptions=setting(config,'engineOptions',struct());
            spacing=setting(config,'minDistanceMm',12);
            validateattributes(spacing,{'numeric'},{'scalar','nonnegative','finite'});
            if ~isfield(grow.engineOptions,'minDistanceFromExistingMm')
                grow.engineOptions.minDistanceFromExistingMm=spacing;
            end
            if ~isfield(grow.engineOptions,'minDistanceAmongNewMm')
                grow.engineOptions.minDistanceAmongNewMm=spacing;
            end
            grow.engineOptions.proposalTag=sprintf('%s_p%d',state.token,r+1);
            grown=nhpulseServiceGrowCandidateLayout(context, ...
                struct('layout',layout,'montage',montage, ...
                'anatomicalExclusion',setting(inputs,'anatomicalExclusion',[])),grow);
            state.rounds{r+2}=struct('layout',grown.artifacts.layout.artifactKey,'leadField','','montage','');
            saveCheckpoint(checkpoint,state);
        end
    end
    % Publish convenient final names; round artifacts never depend on these aliases.
    [~,finalLayout]=nhpulseServiceInternal('record',context,'final-candidate-layout', ...
        'nhpulse.candidateLayout',snapshot(context,state.token,'final_layout.mat',layout.path), ...
        'parentKeys',{layout.artifactKey}, ...
        'parentRoles',{'growthStartingLayout'});
    [~,finalLf]=nhpulseServiceInternal('record',context,'final-lead-field', ...
        'nhpulse.leadField',snapshot(context,state.token,'final_lf.mat',lf.path), ...
        'parentKeys',{layout.artifactKey,inputs.segmentation.artifactKey}, ...
        'parentRoles',{'candidateLayout','electricalSegmentation'},'metadata',lf.artifact.metadata);
    [~,finalMontage]=nhpulseServiceInternal('record',context,'optimized-montage', ...
        'nhpulse.optimizedMontage',snapshot(context,state.token,'final_opt.mat',montage.path), ...
        'parentKeys',{layout.artifactKey,lf.artifactKey,inputs.target.artifactKey}, ...
        'parentRoles',{'candidateLayout','leadField','stimulationTarget'},'metadata',montage.artifact.metadata);
    if ~state.complete, state.complete=true; saveCheckpoint(checkpoint,state); end
    [~,history]=nhpulseServiceInternal('record',context,'candidate-growth','nhpulse.growthRun', ...
        snapshot(context,state.token,'completed.mat',checkpoint), ...
        'label','Iterative candidate growth checkpoints', ...
        'parentKeys',[parents {layout.artifactKey,lf.artifactKey,montage.artifactKey}], ...
        'metadata',struct('rounds',rounds,'nNew',nNew,'mode',model.mode));
    output=nhpulseServiceInternal('result','runCandidateGrowth',context,state, ...
        struct('layout',finalLayout,'leadField',finalLf,'montage',finalMontage,'history',history),config);
end

function file=snapshot(context,token,name,source)
    file=nhpulseServiceInternal('outputPath',context,'growth',fullfile(token,name));
    folder=fileparts(file); if ~isfolder(folder), mkdir(folder); end
    if ~isfile(file), copyfile(source,file); end
end

function value=setting(config,name,fallback)
    value=nhpulseServiceInternal('field',config,name,fallback);
end

function saveCheckpoint(file,state)
    temporary=[file '.pending.mat'];
    state=acsDataOnlyReport(state);
    save(temporary,'state');
    movefile(temporary,file,'f');
end
