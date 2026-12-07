function output = nhpulseCreateSyntheticRun(projectRoot, varargin)
% NHPULSECREATESYNTHETICRUN Create a project or an independent synthetic run.
% New runs reuse verified anatomy/labels from sourceContext. No source products
% or manifests are overwritten. Execution is separate from the setup dialog.
    p = inputParser;
    addParameter(p,'mode','newProject',@isText);
    addParameter(p,'subjectId','nhpulseSyntheticDemo',@isText);
    addParameter(p,'runLabel','Synthetic run',@isText);
    addParameter(p,'runId','',@isText);
    addParameter(p,'preset','syntheticReviewer',@isText);
    addParameter(p,'sourceContext',[],@(x) isempty(x)||isstruct(x));
    addParameter(p,'buildScalp',true,@isBool);
    addParameter(p,'showFigures',true,@isBool);
    parse(p,varargin{:}); opts=p.Results;
    mode=validatestring(char(opts.mode),{'newProject','newRun'});
    subject=char(opts.subjectId);
    if isempty(regexp(subject,'^[A-Za-z0-9][A-Za-z0-9_-]*$','once'))
        error('nhpulseCreateSyntheticRun:BadSubject','Use letters, numbers, underscores, or hyphens for the subject ID.');
    end
    % Resolve against MATLAB's current directory before Java canonicalization.
    projectRoot=char(projectRoot);
    if isempty(projectRoot), error('nhpulseCreateSyntheticRun:MissingFolder','Choose a project folder.'); end
    if isempty(regexp(projectRoot,'^([A-Za-z]:[\\/]|[\\/])','once'))
        projectRoot=fullfile(pwd,projectRoot);
    end
    if usejava('jvm'), projectRoot=char(java.io.File(projectRoot).getCanonicalPath()); end
    source=opts.sourceContext;
    if strcmp(mode,'newRun')
        if ~isfolder(projectRoot) || isempty(source)
            error('nhpulseCreateSyntheticRun:MissingSource','Select a synthetic run in an existing project first.');
        end
        if (ispc && ~strcmpi(projectRoot,source.projectRoot)) || ...
                (~ispc && ~strcmp(projectRoot,source.projectRoot))
            error('nhpulseCreateSyntheticRun:WrongProject','The source run must belong to this project root.');
        end
        sourceManifest=nhpulseLoadManifest(source.manifestFile);
        metadata=sourceManifest.metadata;
        if ~isfield(metadata,'configurationPreset') || ...
                ~startsWith(lower(char(metadata.configurationPreset)),'synthetic')
            error('nhpulseCreateSyntheticRun:NotSynthetic', ...
                'This setup flow currently supports synthetic runs only.');
        end
        anatomy=nhpulseResolveArtifact(source,'anatomy','expectedType','nhpulse.anatomy');
        labels=nhpulseResolveArtifact(source,'segmentation','expectedType','nhpulse.segmentation');
        subject=char(metadata.subjectId);
    elseif isfolder(projectRoot)
        entries=dir(projectRoot);
        entries=entries(~ismember({entries.name},{'.','..'}));
        if ~isempty(entries)
            error('nhpulseCreateSyntheticRun:ProjectNotEmpty', ...
                'Choose a new or empty folder. To use existing anatomy, choose New run.');
        end
    end
    % Validate preset before creating any directories/products.
    cfg=nhpulseExampleConfig(char(opts.preset));
    if ~isfolder(projectRoot), mkdir(projectRoot); end
    manifest=nhpulseCreateManifest(projectRoot,char(opts.runLabel),'runId',char(opts.runId));
    context=nhpulseCreateProjectContext(projectRoot,manifest.runId);
    manifest.runId=context.runId;
    runFolder=fullfile(context.projectRoot,'artifacts',context.runId);
    if isfile(context.manifestFile) || isfolder(runFolder)
        error('nhpulseCreateSyntheticRun:RunExists','Run ID already exists; choose a new run ID.');
    end
    cfg.subjectId=subject; cfg.outputDir=runFolder;
    cfg.showFigures=logical(opts.showFigures); cfg.force=false;
    mkdir(runFolder);
    if strcmp(mode,'newProject')
        synthetic=nhpulseCreateSyntheticRoastReadyData(fullfile(runFolder,'inputs'), ...
            'subjectId',subject,'force',false,'showFigure',opts.showFigures, ...
            'saveFigure',false,'includePhoneScan',false,'includeFiducials',true, ...
            'verbose',true);
        anatomyPath=synthetic.t1File; labelPath=synthetic.maskFile;
    else
        synthetic=[];
        anatomyPath=anatomy.path; labelPath=labels.path;
    end
    metadata=struct('subjectId',subject,'workflow','syntheticApplication', ...
        'configurationPreset',cfg.preset,'leadFieldMode',cfg.leadFieldMode, ...
        'configurationFile',fullfile('artifacts',context.runId,'workflowConfig.mat'));
    if strcmp(mode,'newRun'), metadata.sourceRunId=source.runId; end
    manifest.metadata=metadata;
    configFile=fullfile(runFolder,'workflowConfig.mat');
    save(configFile,'cfg');
    [manifest,~]=nhpulseRegisterArtifact(manifest,'nhpulse.workflowConfiguration',configFile, ...
        'metadata',struct('artifactKey','workflow-configuration'));
    [manifest,anatomyArtifact]=nhpulseRegisterArtifact(manifest,'nhpulse.anatomy',anatomyPath, ...
        'metadata',struct('artifactKey','anatomy'));
    [manifest,~]=nhpulseRegisterArtifact(manifest,'nhpulse.segmentation',labelPath, ...
        'parents',nhpulseArtifactRef(anatomyArtifact,'sourceAnatomy'), ...
        'metadata',struct('artifactKey','segmentation'));
    files=nhpulseSaveManifest(manifest);
    context=nhpulseCreateProjectContext(context.projectRoot,context.runId, ...
        'runLabel',manifest.runLabel,'metadata',metadata,'manifestFile',files.mat);
    scalp=[];
    if opts.buildScalp
        scalp=nhpulseServiceBuildScalp(context,struct('segmentation','segmentation'), ...
            struct('maxFaces',8000,'force',false,'showFigures',opts.showFigures));
    end
    output=struct('context',context,'manifestFiles',files,'config',cfg, ...
        'synthetic',synthetic,'scalp',scalp,'runFolder',runFolder);
end

function tf=isText(value)
    tf=ischar(value)||(isstring(value)&&isscalar(value));
end
function tf=isBool(value)
    tf=(islogical(value)||isnumeric(value))&&isscalar(value);
end
