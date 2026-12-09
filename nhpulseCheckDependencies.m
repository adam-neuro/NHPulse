function report = nhpulseCheckDependencies(varargin)
% NHPULSECHECKDEPENDENCIES Report likely NHPulse MATLAB dependencies.
%
% report = nhpulseCheckDependencies() prints a lightweight dependency report
% for the current MATLAB session. This is a convenience check for reviewers
% and users; it does not replace exercising the synthetic walkthrough.
%
% Name-value options:
%   verbose : print the report [true]
%   probeSpmIo : execute native SPM read/write tests [false]
% Default checks inspect files only; they never launch solver executables.

    p = inputParser;
    p.FunctionName = 'nhpulseCheckDependencies';
    addParameter(p, 'verbose', true, @(x) (islogical(x) || isnumeric(x)) && isscalar(x));
    addParameter(p, 'probeSpmIo', false, @(x) islogical(x) && isscalar(x));
    parse(p, varargin{:});
    verbose = logical(p.Results.verbose);
    started=tic;

    repoRoot = fileparts(mfilename('fullpath'));
    if isempty(repoRoot)
        repoRoot = pwd;
    end
    if verbose
        fprintf('\nNHPulse dependency check (file inventory; no solver execution)\n');
        fprintf('  MATLAB: %s\n  repo: %s\n',version,repoRoot);
    end
    progress(verbose,'Reading local path configuration');
    P = struct();
    if exist('acsPaths', 'file') == 2
        try
            P = acsPaths();
        catch
            P = struct();
        end
    end

    progress(verbose,'Inspecting MATLAB, Image Processing, and Statistics toolboxes');
    % Global ver scans every added library/Contents.m, including large restored
    % dependency trees. Only these product records are needed by this report.
    products = [ver('matlab'), ver('images'), ver('stats')];
    report = struct();
    report.createdOn = char(datetime('now'));
    report.matlabVersion = version;
    report.repoRoot = repoRoot;
    report.products = {products.Name}';
    report.productInventoryScope='MATLAB and required Image Processing/Statistics toolboxes only';
    report.platform = struct('arch', computer('arch'), 'mexext', mexext);

    progress(verbose,'Inspecting iso2mesh platform binary (not executing it)');
    iso2mesh = iso2meshStatus(repoRoot, P);
    progress(verbose,'Inspecting SPM functions and platform binaries');
    spm = spmStatus(p.Results.probeSpmIo,verbose);
    progress(verbose,'Locating GetDP on configured paths and PATH (not executing it)');
    getdpAvailable=hasGetDpExecutable(repoRoot,P);
    progress(verbose,'Locating Gmsh on configured paths and PATH (not executing it)');
    gmshAvailable=hasGmshExecutable(repoRoot,P);
    simpleNiftiIo = hasFunction('nhpulseWriteSimpleNifti') && ...
        hasFunction('nhpulseReadSimpleNifti') && ...
        hasFunction('nhpulseReadNiftiVolume');

    report.core = [
        dependencyItem('MATLAB', true, hasProduct(products, 'MATLAB'), 'MATLAB', ...
            'Required runtime/development environment.');
        dependencyItem('NHPulse simple NIfTI I/O', true, simpleNiftiIo, ...
            'NIfTI utilities', ...
            ['Required for the public synthetic smoke test. These bundled ', ...
             'helpers let the toy workflow read/write simple uncompressed ', ...
             'NIfTI files even when SPM MEX files are unavailable.']);
        dependencyItem('SPM', false, spm.readAvailable, 'SPM', ...
            spm.notes);
        dependencyItem('Image Processing Toolbox', true, ...
            hasProduct(products, 'Image Processing Toolbox') && hasFunction('bwconncomp'), ...
            'Image Processing Toolbox', ...
            'Required for morphology, connected components, hole filling, and image smoothing.');
        dependencyItem('Statistics and Machine Learning Toolbox', true, ...
            hasProduct(products, 'Statistics and Machine Learning Toolbox') && hasFunction('pdist2'), ...
            'Statistics and Machine Learning Toolbox', ...
            'Required by current electrode layout and nearest-neighbor utilities.');
        dependencyItem('CVX', false, hasFunction('cvx_begin'), 'CVX', ...
            'Required for sparse tES optimization routines.');
        dependencyItem('iso2mesh/TetGen', false, iso2mesh.available, ...
            'iso2mesh/TetGen', ...
            iso2mesh.notes);
        dependencyItem('GetDP', false, getdpAvailable, 'GetDP', ...
            'Required for full finite-element solves and lead-field generation.');
        dependencyItem('Gmsh', false, gmshAvailable, 'Gmsh', ...
            'Used by ROAST/GetDP visualization and mesh workflows.');
        dependencyItem('ROAST NIfTI compatibility', false, ...
            hasFunction('load_untouch_nii') && hasFunction('save_untouch_nii') && ...
            simpleNiftiIo, ...
            'ROAST NIfTI compatibility', ...
            ['Required when running ROAST paths that expect load_untouch_nii/', ...
             'save_untouch_nii. NHPulse includes compatibility wrappers that ', ...
             'prefer SPM but can fall back to simple NIfTI I/O for synthetic/demo ', ...
             'files.'])
        ];
    report.iso2mesh = iso2mesh;
    report.spm = spm;

    report.keyFunctions = struct( ...
        'spm_vol', hasFunction('spm_vol'), ...
        'spm_read_vols', hasFunction('spm_read_vols'), ...
        'spm_read_volsWorks', spm.readWorks, ...
        'spm_write_vol', hasFunction('spm_write_vol'), ...
        'spm_write_volWorks', spm.writeWorks, ...
        'nhpulseWriteSimpleNifti', hasFunction('nhpulseWriteSimpleNifti'), ...
        'nhpulseReadSimpleNifti', hasFunction('nhpulseReadSimpleNifti'), ...
        'nhpulseReadNiftiVolume', hasFunction('nhpulseReadNiftiVolume'), ...
        'load_untouch_nii', hasFunction('load_untouch_nii'), ...
        'save_untouch_nii', hasFunction('save_untouch_nii'), ...
        'bwconncomp', hasFunction('bwconncomp'), ...
        'imgaussfilt3', hasFunction('imgaussfilt3'), ...
        'pdist2', hasFunction('pdist2'), ...
        'knnsearch', hasFunction('knnsearch'), ...
        'cvx_begin', hasFunction('cvx_begin'), ...
        'inpolyhedron', hasFunction('inpolyhedron'), ...
        'polyshape', hasFunction('polyshape'), ...
        'triangulation', hasFunction('triangulation'));

    report.syntheticSmokeLikely = all([ ...
        report.core(strcmp({report.core.name}, 'NHPulse simple NIfTI I/O')).available, ...
        report.core(strcmp({report.core.name}, 'Image Processing Toolbox')).available, ...
        report.core(strcmp({report.core.name}, 'Statistics and Machine Learning Toolbox')).available]);

    report.fullWorkflowLikely = report.syntheticSmokeLikely && ...
        spm.readAvailable && ...
        spm.writeAvailable && ...
        report.core(strcmp({report.core.name}, 'ROAST NIfTI compatibility')).available && ...
        report.core(strcmp({report.core.name}, 'CVX')).available && ...
        report.core(strcmp({report.core.name}, 'iso2mesh/TetGen')).available && ...
        report.core(strcmp({report.core.name}, 'GetDP')).available;

    report.elapsedSeconds=toc(started);
    report.executablesExecuted=false;
    if verbose
        printReport(report);
    end
end

function item = dependencyItem(name, requiredForCore, available, dependencyKey, notes)
    info = nhpulseDependencyInfo(dependencyKey);
    item = struct('name', name, ...
        'requiredForCore', logical(requiredForCore), ...
        'available', logical(available), ...
        'projectUrl', info.projectUrl, ...
        'installUrl', info.installUrl, ...
        'configField', info.configField, ...
        'setupHint', info.setupHint, ...
        'notes', notes);
end

function tf = hasProduct(products, productName)
    tf = any(strcmpi({products.Name}, productName));
end

function tf = hasFunction(functionName)
    tf = exist(functionName, 'file') == 2 || exist(functionName, 'builtin') == 5 || ...
        exist(functionName, 'class') == 8;
end

function tf = hasGetDpExecutable(repoRoot, P)
    names = {'getdp', 'getdp.exe', 'getdpMac'};
    candidates = [{getField(P, 'getdpExecutable')}, ...
        cellfun(@(name) fullfile(repoRoot, 'lib', 'getdp-3.2.0', 'bin', name), ...
        names, 'UniformOutput', false)];
    tf = any(cellfun(@isUsableExecutablePath,candidates));
    if tf, return; end
    tf=any(cellfun(@isUsableExecutablePath,bundledExecutableCandidates(repoRoot,'getdp')));
    if ~tf, tf=anyExecutableOnPath(names); end
end

function tf = hasGmshExecutable(repoRoot, P)
    names = {'gmsh', 'gmsh.exe'};
    candidates = [{getField(P, 'gmshExecutable')}, ...
        cellfun(@(name) fullfile(repoRoot, 'lib', 'gmsh', name), ...
        names, 'UniformOutput', false), ...
        {fullfile(repoRoot, 'lib', 'gmsh', 'Gmsh.app')}];
    tf = any(cellfun(@isUsableExecutablePath, candidates)) || ...
        anyExecutableOnPath(names);
end

function candidates = bundledExecutableCandidates(repoRoot, prefix)
    candidates = {};
    listing = dir(fullfile(repoRoot, 'lib', [prefix '*']));
    names = executableNames(prefix);
    for i = 1:numel(listing)
        if ~listing(i).isdir
            continue;
        end
        base = fullfile(listing(i).folder, listing(i).name);
        for j = 1:numel(names)
            candidates{end + 1} = fullfile(base, 'bin', names{j}); %#ok<AGROW>
            candidates{end + 1} = fullfile(base, names{j}); %#ok<AGROW>
        end
    end
    % Deliberately bounded: never recurse into unrelated packages or .app trees.
end

function names = executableNames(prefix)
    switch lower(prefix)
        case 'getdp'
            names = {'getdp', 'getdp.exe', 'getdpMac'};
        otherwise
            names = {prefix, [prefix '.exe']};
    end
end

function value = getField(S, fieldName)
    if isstruct(S) && isfield(S, fieldName) && ~isempty(S.(fieldName))
        value = char(S.(fieldName));
    else
        value = '';
    end
end

function tf = isUsableExecutablePath(fileName)
    fileName = char(fileName);
    if isempty(fileName)
        tf = false;
        return;
    end
    fileName = resolveMacAppExecutable(fileName);
    tf = isExecutableFile(fileName);
end

function tf = anyExecutableOnPath(names)
    tf = false;
    folders=strsplit(getenv('PATH'),pathsep);
    for i=1:numel(folders)
        folder=strtrim(folders{i});
        if isempty(folder), continue; end
        if numel(folder)>=2 && folder(1)=='"' && folder(end)=='"', folder=folder(2:end-1); end
        for j=1:numel(names)
            if isExecutableFile(fullfile(folder,names{j}))
                tf=true; return;
            end
        end
    end
end

function status = spmStatus(probeIo,verbose)
    status = struct();
    status.hasReadFunctions = hasFunction('spm_vol') && hasFunction('spm_read_vols');
    status.hasWriteFunctions = hasFunction('spm_write_vol') && hasFunction('spm_type');
    status.readWorks = false;
    status.readError = '';
    status.writeWorks = false;
    status.writeError = '';
    status.readAvailable = false;
    status.writeAvailable = false;
    status.ioProbed = probeIo;
    status.missingReadBinaries={}; status.missingWriteBinaries={};
    if ~probeIo
        root=fileparts(which('spm_vol'));
        writeRoot=fileparts(which('spm_write_vol'));
        status.missingReadBinaries=missingFiles({fullfile(root,['spm_slice_vol.' mexext]), ...
            fullfile(root,'@file_array','private',['file2mat.' mexext])});
        status.missingWriteBinaries=missingFiles({fullfile(writeRoot,'@file_array','private',['mat2file.' mexext])});
        status.readAvailable=status.hasReadFunctions && isempty(status.missingReadBinaries);
        status.writeAvailable=status.hasWriteFunctions && isempty(status.missingWriteBinaries);
        if ~status.hasReadFunctions
            status.notes='SPM read functions are missing. Full ROAST/SPM workflows require an SPM installation.';
        elseif ~status.readAvailable || ~status.writeAvailable
            missing=[status.missingReadBinaries,status.missingWriteBinaries];
            status.notes=['SPM functions found, but required platform MEX files are missing: ' strjoin(missing,', ') ...
                '. Install a compiled SPM release matching MATLAB''s platform. No native code was executed.'];
        else
            status.notes=['SPM functions and platform binaries found; read/write execution has NOT been tested. ' ...
                'After trusting the download and resolving macOS quarantine, run nhpulseCheckDependencies(''probeSpmIo'',true).'];
        end
        return;
    end

    if status.hasReadFunctions && hasFunction('nhpulseWriteSimpleNifti')
        progress(verbose,'Running optional SPM native read probe; macOS may display a security prompt');
        [status.readWorks, status.readError] = spmCanReadTinyNifti();
    end
    status.readAvailable = status.readWorks;

    if status.hasWriteFunctions
        progress(verbose,'Running optional SPM native write probe; macOS may display a security prompt');
        [status.writeWorks, status.writeError] = spmCanWriteTinyNifti();
    end
    status.writeAvailable=status.writeWorks;

    if ~status.hasReadFunctions
        status.notes = ['SPM read functions are missing. The synthetic ', ...
            'smoke test can use NHPulse simple NIfTI I/O, but full ', ...
            'ROAST/SPM segmentation and many real-subject utilities require SPM.'];
    elseif ~status.readWorks
        status.notes = ['SPM read functions are on the MATLAB path, but SPM ', ...
            'could not read a tiny NIfTI file. This often means downloaded ', ...
            'SPM MEX files are not compiled or cleared for this platform. ', ...
            'The synthetic smoke test can fall back to NHPulse simple NIfTI ', ...
            'I/O, but full ROAST/SPM workflows still need working SPM MEX files.'];
        if ~isempty(status.readError)
            status.notes = sprintf('%s Last SPM read error: %s', ...
                status.notes, status.readError);
        end
    elseif status.writeWorks
        status.notes = ['SPM read/write functions are available. This is ', ...
            'the expected state for full ROAST/SPM segmentation paths.'];
    elseif status.hasWriteFunctions
        status.notes = ['SPM read functions are available, but SPM could ', ...
            'not write a tiny NIfTI file. This often means downloaded SPM ', ...
            'MEX files are not compiled or cleared for this platform. ', ...
            'NHPulse synthetic/demo writes can use nhpulseWriteSimpleNifti, ', ...
            'but full SPM segmentation may still need a working SPM install.'];
        if ~isempty(status.writeError)
            status.notes = sprintf('%s Last SPM write error: %s', ...
                status.notes, status.writeError);
        end
    else
        status.notes = ['SPM read functions are available, but SPM write ', ...
            'functions are missing. NHPulse synthetic/demo writes can use ', ...
            'nhpulseWriteSimpleNifti, but full SPM segmentation may still ', ...
            'need a complete SPM install.'];
    end
end

function [tf, message] = spmCanReadTinyNifti()
    tf = false;
    message = '';
    fileName = [tempname '.nii'];
    warningState = warning;
    cleanup = onCleanup(@() restoreWarningAndDelete(warningState, fileName));
    try
        warning('off', 'all');
        nhpulseWriteSimpleNifti(fileName, uint8(ones(2, 2, 2)), eye(4), ...
            'uint8', 'NHPulse SPM read probe');
        V = spm_vol(fileName);
        data = spm_read_vols(V);
        tf = isequal(size(data), [2 2 2]) && all(data(:) == 1);
        if ~tf
            message = 'SPM read returned unexpected data for the tiny NIfTI probe.';
        end
    catch ME
        message = compactErrorMessage(ME.message);
    end
    clear cleanup
end

function [tf, message] = spmCanWriteTinyNifti()
    tf = false;
    message = '';
    fileName = [tempname '.nii'];
    warningState = warning;
    cleanup = onCleanup(@() restoreWarningAndDelete(warningState, fileName));
    try
        warning('off', 'all');
        V = struct();
        V.fname = fileName;
        V.dim = [2 2 2];
        V.dt = [2 0];
        V.mat = eye(4);
        V.pinfo = [1; 0; 0];
        V.descrip = 'NHPulse SPM write probe';
        spm_write_vol(V, uint8(ones(2, 2, 2)));
        tf = exist(fileName, 'file') == 2;
    catch ME
        message = compactErrorMessage(ME.message);
    end
    clear cleanup
end

function restoreWarningAndDelete(warningState, fileName)
    warning(warningState);
    if exist(fileName, 'file') == 2
        try
            delete(fileName);
        catch
        end
    end
end

function txt = compactErrorMessage(txt)
    txt = regexprep(char(txt), '\s+', ' ');
    maxLen = 240;
    if numel(txt) > maxLen
        txt = [txt(1:maxLen - 3) '...'];
    end
end

function printReport(report)
    fprintf('\nNHPulse dependency check\n');
    fprintf('  MATLAB: %s\n', report.matlabVersion);
    fprintf('  repo: %s\n\n', report.repoRoot);
    for i = 1:numel(report.core)
        item = report.core(i);
        status = 'missing';
        if item.available
            status = 'available';
        end
        requiredText = 'optional';
        if item.requiredForCore
            requiredText = 'core';
        end
        fprintf('  %-40s %-9s %s\n', item.name, status, requiredText);
    end
    fprintf('\n  synthetic smoke test likely runnable: %s\n', yesNo(report.syntheticSmokeLikely));
    fprintf('  full lead-field workflow likely runnable: %s\n\n', yesNo(report.fullWorkflowLikely));
    fprintf('  Inventory completed in %.1f s; solver executables were not launched.\n',report.elapsedSeconds);
    if ~report.spm.ioProbed
        fprintf('  SPM native I/O was not tested; readWorks/writeWorks=false means untested here, not a failed probe.\n');
        fprintf('  Optional functional check: nhpulseCheckDependencies(''probeSpmIo'',true)\n\n');
    end
    if isfield(report, 'spm') && report.spm.hasReadFunctions && ...
            (~report.spm.readWorks || ...
             (report.spm.hasWriteFunctions && ~report.spm.writeWorks))
        fprintf('  SPM note:\n');
        fprintf('    %s\n\n', report.spm.notes);
    end
    missing = report.core(~[report.core.available]);
    if ~isempty(missing)
        fprintf('  Missing dependency help:\n');
        for i = 1:numel(missing)
            item = missing(i);
            fprintf('    %s: %s\n', item.name, ...
                nhpulseCommandWindowLink(item.installUrl, item.installUrl));
            if ~isempty(item.configField)
                fprintf('      local.paths.json field: %s\n', item.configField);
            end
            if ~isempty(item.notes)
                fprintf('      Status: %s\n', item.notes);
            end
            fprintf('      %s\n', item.setupHint);
        end
        fprintf('\n');
    end
end

function progress(verbose,message)
    if verbose, fprintf('  Checking: %s ...\n',message); drawnow limitrate; end
end

function missing=missingFiles(files)
    missing=files(~cellfun(@isExistingFile,files));
end

function status = iso2meshStatus(repoRoot, P)
    folder = resolveIso2meshFolder(repoRoot, P);
    cgalv2mPath = which('cgalv2m');
    hasMatlabFunctions = hasFunction('cgalv2m') || ...
        hasFunction('surf2mesh') || hasFunction('vol2mesh');
    if isempty(folder) && ~isempty(cgalv2mPath)
        folder = inferIso2meshRoot(cgalv2mPath);
    end

    if ispc
        cgalName = 'cgalmesh.exe';
    else
        cgalName = ['cgalmesh.' mexext];
    end
    cgalPath = '';
    if ~isempty(folder)
        cgalPath = fullfile(folder, 'bin', cgalName);
    end
    cgalExists = isExistingFile(cgalPath);
    cgalExecutable = cgalExists && isExecutableFile(cgalPath);
    available = hasMatlabFunctions && cgalExists && cgalExecutable;

    if ~hasMatlabFunctions
        notes = 'iso2mesh MATLAB functions are not on the MATLAB path.';
    elseif isempty(folder)
        notes = 'iso2mesh functions are on the path, but the iso2mesh root folder could not be resolved.';
    elseif ~cgalExists
        notes = sprintf(['iso2mesh is on the path, but the platform CGAL ', ...
            'mesher is missing: %s. Download the %s binary or a full iso2mesh ', ...
            'release for this MATLAB platform.'], cgalPath, cgalName);
    elseif ~cgalExecutable
        notes = sprintf(['The iso2mesh CGAL mesher exists but is not executable: ', ...
            '%s. On macOS run nhpulseClearMacQuarantine(''iso2mesh'') ', ...
            'or chmod u+x the file.'], cgalPath);
    else
        notes = sprintf('iso2mesh functions and %s are available.', cgalName);
    end

    status = struct();
    status.available = available;
    status.folder = folder;
    status.cgalMeshBinary = cgalPath;
    status.hasMatlabFunctions = hasMatlabFunctions;
    status.cgalMeshExists = cgalExists;
    status.cgalMeshExecutable = cgalExecutable;
    status.notes = notes;
end

function folder = resolveIso2meshFolder(repoRoot, P)
    candidates = {};
    if isstruct(P) && isfield(P, 'iso2meshPath') && ~isempty(P.iso2meshPath)
        candidates{end + 1} = P.iso2meshPath; %#ok<AGROW>
    end
    candidates{end + 1} = fullfile(repoRoot, 'lib', 'iso2mesh'); %#ok<AGROW>
    cgalv2mPath = which('cgalv2m');
    if ~isempty(cgalv2mPath)
        candidates{end + 1} = inferIso2meshRoot(cgalv2mPath); %#ok<AGROW>
    end
    folder = '';
    for i = 1:numel(candidates)
        candidate = char(candidates{i});
        if ~isempty(candidate) && exist(candidate, 'dir') == 7
            folder = candidate;
            return;
        end
    end
end

function folder = inferIso2meshRoot(fileName)
    folder = fileparts(fileName);
end

function tf = isExecutableFile(fileName)
    fileName = resolveMacAppExecutable(fileName);
    tf = isExistingFile(fileName);
    if tf && isunix
        [ok, attrs] = fileattrib(fileName);
        if ok && isstruct(attrs)
            tf = logical(attrs.UserExecute || attrs.GroupExecute || ...
                attrs.OtherExecute);
        else
            tf = false;
        end
    end
end

function tf = isExistingFile(fileName)
    if isempty(fileName) || exist(fileName, 'dir') == 7
        tf = false;
        return;
    end
    tf = exist(fileName, 'file') ~= 0;
end

function fileName = resolveMacAppExecutable(fileName)
    fileName = char(fileName);
    if ismac && endsWith(fileName, '.app') && exist(fileName, 'dir') == 7
        candidates = { ...
            fullfile(fileName, 'Contents', 'MacOS', 'gmsh'), ...
            fullfile(fileName, 'Contents', 'MacOS', 'Gmsh')};
        for i = 1:numel(candidates)
            if isExistingFile(candidates{i})
                fileName = candidates{i};
                return;
            end
        end
    end
end

function value = yesNo(tf)
    if tf
        value = 'yes';
    else
        value = 'no';
    end
end
