function record = nhpulseLogValidation(outputDir, varargin)
% NHPULSELOGVALIDATION Verify walkthrough products and append a test record.
% Run on the test machine, then review/commit docs/validation.md.
% No usernames, hostnames, or local output paths are written to the document.
% With no arguments, use the selected open app run, then known workspace
% context/cfg variables, otherwise prompt for a manifest. No workspace required.
% Explicit input: project context, manifest MAT file, or project/output folder.
% Options: runId, leadFieldMode (optional consistency check), subjectId, notes,
% validationFile (defaults to this checkout's docs/validation.md).
    repoRoot = fileparts(mfilename('fullpath'));
    if nargin<1, outputDir=[]; end
    names={'leadFieldMode','subjectId','runId','notes','validationFile'};
    if isText(outputDir) && any(strcmpi(char(outputDir),names))
        varargin=[{outputDir},varargin]; outputDir=[];
    end
    p = inputParser;
    addRequired(p,'outputDir',@(x) isempty(x)||isText(x)||isstruct(x));
    addParameter(p,'leadFieldMode','',@isText);
    addParameter(p,'subjectId','',@isText);
    addParameter(p,'runId','',@isText);
    addParameter(p,'notes','',@isText);
    addParameter(p,'validationFile',fullfile(repoRoot,'docs','validation.md'),@isText);
    parse(p,outputDir,varargin{:});
    opts = p.Results;
    [context,legacyFolder]=resolveContext(outputDir,char(opts.runId));
    if ~isempty(context) && ~isempty(opts.runId) && ~strcmpi(char(opts.runId),context.runId)
        error('nhpulseLogValidation:RunMismatch', ...
            'The selected context is run %s, not %s. Select the intended run or pass its manifest file.',context.runId,char(opts.runId));
    end
    mode=char(opts.leadFieldMode); modeSource='explicit tester declaration (legacy filenames)';
    if ~isempty(context)
        verification=nhpulseVerifyRun(context);
        if ~isempty(mode) && ~strcmpi(mode,verification.leadFieldMode)
            error('nhpulseLogValidation:ModeMismatch','Requested mode %s disagrees with saved run mode %s.',mode,verification.leadFieldMode);
        end
        mode=verification.leadFieldMode; modeSource=verification.modeSource;
        opts.subjectId=verification.subjectId;
    else
        if isempty(mode)
            error('nhpulseLogValidation:LegacyModeRequired', ...
                'No run manifest was found. For legacy scripted outputs, supply leadFieldMode explicitly, or select a manifest-backed project.');
        end
        mode=validatestring(mode,{'dummy','roast'});
        if isempty(opts.subjectId), opts.subjectId='nhpulseSyntheticDemo'; end
        verification=nhpulseVerifySyntheticWalkthrough(char(legacyFolder), ...
            'subjectId',char(opts.subjectId),'requireFinalCap',true, ...
            'requireRealLeadField',strcmp(mode,'roast'),'verbose',true);
    end
    record = struct('recordedAt',char(datetime('now','TimeZone','local', ...
        'Format','yyyy-MM-dd HH:mm:ss Z')), 'platform',computer, ...
        'matlabVersion',version,'matlabRelease',version('-release'), ...
        'leadFieldMode',mode,'subjectId',char(opts.subjectId), ...
        'notes',char(opts.notes),'verification',verification, ...
        'validationFile',char(opts.validationFile));
    if ispc
        [status,os] = system('ver');
    elseif ismac
        [status,os] = system('sw_vers');
    else
        [status,os] = system('uname -sr');
    end
    if status~=0, os=computer; end
    record.os = strtrim(regexprep(os,'\s+',' '));
    record.modeSource=modeSource;
    if ~isempty(context), record.runId=context.runId; end
    record.checkoutRevision = checkoutRevision(repoRoot);
    products = ver;
    record.installedProducts = products;
    productLabels = arrayfun(@(x) [x.Name ' ' x.Version],products,'UniformOutput',false);
    lines = {['### ' record.recordedAt ' - ' record.platform]; ''; ...
        ['OS: ' record.os]; ''; ...
        ['MATLAB: ' record.matlabVersion ' (' record.matlabRelease ').']; ''; ...
        ['Checkout HEAD: `' record.checkoutRevision '` (uncommitted changes not assessed).']; ''; ...
        ['Run subject: `' record.subjectId '`, lead-field mode `' mode '` (' modeSource ').']; ''; ...
        sprintf('Automatic product verification: PASS (%d/%d required checks).', ...
        verification.nRequiredPassed,verification.nRequired); ''; ...
        'Product checks do not establish numerical accuracy, physical fit, or success of every GUI interaction.'; ''};
    if ~isempty(strtrim(record.notes))
        lines = [lines; {['Tester observations: ' record.notes]; ''}];
    end
    lines = [lines; {['Installed MATLAB products (not necessarily all required): ' ...
        strjoin(productLabels,'; ') '.']; ''}];
    assert(isfile(record.validationFile),'Validation document not found: %s',record.validationFile);
    heading = '## Recorded Walkthrough Validations';
    if ~contains(fileread(record.validationFile),heading)
        lines = [{heading; ''}; lines];
    end
    [fid,message] = fopen(record.validationFile,'a','n','UTF-8');
    if fid<0, error('nhpulseLogValidation:CannotWrite','%s',message); end
    cleanup = onCleanup(@() fclose(fid));
    count = fprintf(fid,'\n%s\n',strjoin(lines,newline));
    if count<0, error('nhpulseLogValidation:WriteFailed','Could not write validation entry.'); end
    fprintf('\nValidation record appended to: %s\nReview before committing.\n',record.validationFile);
end

function [context,resolvedFolder]=resolveContext(reference,runId)
    context=[];
    resolvedFolder=reference;
    if isempty(reference)
        figures=findall(groot,'Type','figure'); found={};
        for i=1:numel(figures)
            if isappdata(figures(i),'nhpulseGetContext')
                callback=getappdata(figures(i),'nhpulseGetContext');
                try
                    found{end+1}=callback(); %#ok<AGROW>
                catch
                    % A project window without a selected run is not a candidate.
                end
            end
        end
        if numel(found)>1
            paths=cellfun(@(x) x.manifestFile,found,'UniformOutput',false);
            if numel(unique(paths))>1
                error('nhpulseLogValidation:AmbiguousRun','Multiple app runs are open. Pass a project context or manifest file explicitly.');
            end
        end
        if ~isempty(found), context=found{1}; return; end
        for name={'context','projectContext'}
            if evalin('base',sprintf('exist(''%s'',''var'')',name{1}))
                value=evalin('base',name{1});
                if isstruct(value) && isfield(value,'schema') && strcmp(value.schema,'nhpulse.projectContext')
                    context=value; return;
                end
            end
        end
        if evalin('base','exist(''cfg'',''var'')')
            cfg=evalin('base','cfg');
            if isstruct(cfg) && isfield(cfg,'outputDir'), reference=cfg.outputDir; end
        end
        if isempty(reference)
            [file,folder]=uigetfile('nhpulse-manifest.mat','Select completed NHPulse run manifest');
            if isequal(file,0), error('nhpulseLogValidation:Cancelled','No run selected; nothing recorded.'); end
            reference=fullfile(folder,file);
        end
    end
    if isstruct(reference)
        if ~isfield(reference,'manifestFile'), error('nhpulseLogValidation:BadContext','Pass a project context or manifest file.'); end
        context=reference; return;
    end
    reference=char(reference);
    resolvedFolder=reference;
    if isfile(reference)
        manifest=nhpulseLoadManifest(reference);
        context=nhpulseCreateProjectContext(manifest.projectRoot,manifest.runId, ...
            'manifestFile',reference,'runLabel',manifest.runLabel,'metadata',manifest.metadata);
        return;
    end
    project=nhpulseOpenProject(reference,'verifyContent',false,'discoverLegacy',false,'verbose',false);
    runs=project.runs;
    if isempty(runs), return; end
    if isempty(runId)
        session=nhpulseAppSession('load',reference);
        if isfield(session.selection,'manifestFile')
            selected=char(session.selection.manifestFile);
            if ~isfile(selected), selected=fullfile(reference,selected); end
            index=find(strcmp({runs.manifestFile},selected),1);
            if ~isempty(index), runs=runs(index); end
        end
    else
        runs=runs(strcmp({runs.runId},runId));
    end
    if numel(runs)~=1
        error('nhpulseLogValidation:AmbiguousRun','Select one run using runId or pass its manifest file. Nothing recorded.');
    end
    run=runs(1);
    context=nhpulseCreateProjectContext(run.manifest.projectRoot,run.runId, ...
        'manifestFile',run.manifestFile,'runLabel',run.runLabel,'metadata',run.manifest.metadata);
end

function revision = checkoutRevision(repoRoot)
    revision = 'unavailable';
    gitDir = fullfile(repoRoot,'.git');
    if isfile(gitDir)
        pointer = strtrim(fileread(gitDir));
        if ~startsWith(pointer,'gitdir: '), return; end
        gitDir = strtrim(extractAfter(pointer,'gitdir: '));
        if ~isfolder(gitDir), gitDir=fullfile(repoRoot,gitDir); end
    end
    headFile = fullfile(gitDir,'HEAD');
    if ~isfile(headFile), return; end
    head = strtrim(fileread(headFile));
    if startsWith(head,'ref: ')
        ref = strtrim(extractAfter(head,'ref: '));
        if isfile(fullfile(gitDir,ref))
            head = strtrim(fileread(fullfile(gitDir,ref)));
        elseif isfile(fullfile(gitDir,'packed-refs'))
            match = regexp(fileread(fullfile(gitDir,'packed-refs')), ...
                ['(?m)^([0-9a-f]+) ' regexptranslate('escape',ref) '\r?$'],'tokens','once');
            if isempty(match), return; end
            head = match{1};
        else
            return;
        end
    end
    if ~isempty(regexp(head,'^[0-9a-f]{40,64}$','once')), revision=head; end
end

function tf = isText(value)
    tf = ischar(value) || (isstring(value) && isscalar(value));
end
