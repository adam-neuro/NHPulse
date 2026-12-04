function record = nhpulseLogValidation(outputDir, varargin)
% NHPULSELOGVALIDATION Verify walkthrough products and append a test record.
% Run on the test machine, then review/commit docs/validation.md.
% No usernames, hostnames, or local output paths are written to the document.
% Options: leadFieldMode (required: dummy/roast), subjectId, notes,
% validationFile (defaults to this checkout's docs/validation.md).
    repoRoot = fileparts(mfilename('fullpath'));
    p = inputParser;
    addRequired(p,'outputDir',@isText);
    addParameter(p,'leadFieldMode','',@isText);
    addParameter(p,'subjectId','nhpulseSyntheticDemo',@isText);
    addParameter(p,'notes','',@isText);
    addParameter(p,'validationFile',fullfile(repoRoot,'docs','validation.md'),@isText);
    parse(p,outputDir,varargin{:});
    opts = p.Results;
    mode = validatestring(char(opts.leadFieldMode),{'dummy','roast'});
    verification = nhpulseVerifySyntheticWalkthrough(char(outputDir), ...
        'subjectId',char(opts.subjectId),'requireFinalCap',true, ...
        'requireRealLeadField',strcmp(mode,'roast'),'verbose',true);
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
    record.checkoutRevision = checkoutRevision(repoRoot);
    products = ver;
    record.installedProducts = products;
    productLabels = arrayfun(@(x) [x.Name ' ' x.Version],products,'UniformOutput',false);
    lines = {['### ' record.recordedAt ' - ' record.platform]; ''; ...
        ['OS: ' record.os]; ''; ...
        ['MATLAB: ' record.matlabVersion ' (' record.matlabRelease ').']; ''; ...
        ['Checkout HEAD: `' record.checkoutRevision '` (uncommitted changes not assessed).']; ''; ...
        ['Walkthrough: `' record.subjectId '`, user-reported lead-field mode `' mode '`.']; ''; ...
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
