function output = nhpulseServicePrepareSyntheticImplantTrace(context, inputs, config)
% NHPULSESERVICEPREPARESYNTHETICIMPLANTTRACE Prepare a demo trace after cropping.
% Only app-generated synthetic traces are refreshed automatically when stale.
    if nargin<3, config=struct(); end
    nhpulseServiceInternal('validateContext',context);
    metadata=context.metadata;
    synthetic=(isfield(metadata,'configurationPreset') && ...
        startsWith(lower(char(metadata.configurationPreset)),'synthetic')) || ...
        (isfield(metadata,'workflow') && contains(lower(char(metadata.workflow)),'synthetic'));
    if ~synthetic
        error('nhpulseServicePrepareSyntheticImplantTrace:NotSynthetic', ...
            'Real-subject projects require an observed implant trace; no synthetic trace was created.');
    end
    scalp=nhpulseResolveArtifact(context,inputs.scalp,'expectedType','nhpulse.scalpModel');
    preset='syntheticReviewer';
    if isfield(metadata,'configurationPreset'), preset=metadata.configurationPreset; end
    workflowConfig=nhpulseExampleConfig(preset);
    configHandle=[];
    try
        configHandle=nhpulseResolveArtifact(context,'workflow-configuration', ...
            'expectedType','nhpulse.workflowConfiguration');
    catch ME
        if ~strcmp(ME.identifier,'nhpulseResolveArtifact:NotFound'), rethrow(ME); end
    end
    if ~isempty(configHandle)
        saved=load(configHandle.path,'cfg');
        workflowConfig=saved.cfg;
    end
    radius=nhpulseServiceInternal('field',config,'radiusMm',workflowConfig.demoHeadpostRadiusMm);
    existing=[];
    try
        existing=nhpulseResolveArtifact(context,'implant-trace', ...
            'expectedType','nhpulse.implantTrace','requireCurrent',false);
    catch ME
        if ~strcmp(ME.identifier,'nhpulseResolveArtifact:NotFound'), rethrow(ME); end
    end
    regenerate=isempty(existing);
    if ~isempty(existing)
        info=existing.artifact.metadata;
        generated=isfield(info,'syntheticTrace') && isequal(info.syntheticTrace,true);
        regenerate=generated && (~strcmp(existing.status,'current') || ...
            ~isfield(info,'radiusMm') || ~isequal(info.radiusMm,radius));
        if ~generated && ~strcmp(existing.status,'current')
            error('nhpulseServicePrepareSyntheticImplantTrace:ObservedTraceStale', ...
                'The existing observed implant trace is stale. Update it explicitly; it was not replaced with synthetic data.');
        end
    end
    if regenerate
        file=nhpulseServiceInternal('outputPath',context,'geometry','syntheticHeadpostTrace.mat');
        nhpulseCreateSyntheticHeadpostTrace(scalp.path,'outputFile',file, ...
            'radiusMm',radius,'nPoints',72,'showFigure',false,'saveFigure',false, ...
            'verbose',nhpulseServiceInternal('field',config,'verbose',true));
        parents={scalp.artifactKey}; roles={'observationSurface'};
        if ~isempty(configHandle)
            parents{end+1}=configHandle.artifactKey; roles{end+1}='workflowConfiguration';
        end
        [record,handle]=nhpulseServiceInternal('record',context,'implant-trace', ...
            'nhpulse.implantTrace',file,'label','Synthetic observed headpost trace', ...
            'parentKeys',parents,'parentRoles',roles, ...
            'metadata',struct('syntheticTrace',true,'radiusMm',radius));
    else
        handle=existing; record=existing.artifact;
    end
    output=nhpulseServiceInternal('result','prepareSyntheticImplantTrace',context, ...
        struct('workflowConfig',workflowConfig,'regenerated',regenerate), ...
        struct('trace',handle,'records',record),config);
end
