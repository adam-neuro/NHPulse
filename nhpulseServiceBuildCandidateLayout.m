function output = nhpulseServiceBuildCandidateLayout(context, inputs, config)
% NHPULSESERVICEBUILDCANDIDATELAYOUT Build/register a candidate tES layout.

    if nargin < 3, config = struct(); end
    eegOnly = strcmpi(nhpulseServiceInternal('field', config, ...
        'layoutKind', 'tes'), 'eegOnly');
    nhpulseServiceInternal('validateContext', context);
    anatomy = resolveRequired(context, inputs, 'anatomy', 'nhpulse.anatomy');
    segmentation = resolveRequired(context, inputs, 'segmentation', ...
        'nhpulse.segmentation');
    scalp = resolveRequired(context, inputs, 'scalp', 'nhpulse.scalpModel');
    exclusion = resolveOptional(context, inputs, 'anatomicalExclusion', ...
        'nhpulse.exclusion');
    implants = resolveMany(context, inputs, 'implantExclusions', ...
        'nhpulse.exclusion');
    key = nhpulseServiceInternal('field', config, ...
        'artifactKey', 'candidate-layout');
    outputFile = nhpulseServiceInternal('field', config, 'outputFile', ...
        nhpulseServiceInternal('outputPath', context, 'layout', ...
        'candidate_customLocations'));
    engine=nhpulseServiceInternal('field',config,'engineOptions',struct());
    targetOptions = nhpulseServiceInternal('field', config, ...
        'targetOptions',nhpulseServiceInternal('field',engine,'targetOptions',struct()));
    if isfield(engine,'targetOptions'), engine=rmfield(engine,'targetOptions'); end
    fiducials=[];
    if eegOnly
        [targetOptions,fiducials]=nhpulseEegLayoutOptions(context,inputs,config,scalp,targetOptions);
    end
    if ~isempty(implants)
        files = {implants.path};
        [centers, radii] = acsPlacementExclusionsFromImplantFiles(files, ...
            'verbose', false);
        targetOptions.exclusionCenters = centers;
        targetOptions.exclusionRadiusMM = radii;
    end
    args = nhpulseServiceInternal('options',engine);
    if eegOnly
        count = nhpulseServiceInternal('field', config, 'nElectrodes', 16);
        names = arrayfun(@(i) sprintf('customEEG%d',i), (1:count)', ...
            'UniformOutput', false);
        args = [args, {'electrodeNames', names}];
    end
    earFile = '';
    earMode = 'never';
    if ~isempty(exclusion)
        earFile = exclusion.path;
    end
    result = acsMakeRoastCapMakerLayout(anatomy.path, args{:}, ...
        'maskFile', segmentation.path, 'surfaceSource', 'capMaker', ...
        'skinCacheFile', scalp.path, ...
        'nElectrodes', nhpulseServiceInternal('field', config, 'nElectrodes', 16), ...
        'outputFile', outputFile, 'targetOptions', targetOptions, ...
        'earExclusionMode', earMode, 'earExclusionFile', earFile, ...
        'forceLayout', nhpulseServiceInternal('field', config, 'force', false), ...
        'showFigures', nhpulseServiceInternal('field', config, 'showFigures', true), ...
        'saveFigures', nhpulseServiceInternal('field', config, 'saveFigures', true), ...
        'verbose', nhpulseServiceInternal('field', config, 'verbose', true));
    parentHandles = [{scalp}, {segmentation}, wrapOptional(exclusion), wrapOptional(fiducials), ...
        num2cell(implants)];
    [parentKeys, parentRoles] = parentInfo(parentHandles);
    type = 'nhpulse.candidateLayout'; label = 'Candidate tES layout';
    if eegOnly
        type = 'nhpulse.combinedLayout'; label = 'Final EEG-only layout';
        result.siteRoles = repmat({'EEG'}, numel(result.names), 1);
        result.eegNames = result.names;
        result.tesNames = cell(0,1); result.tesCurrentsMa = zeros(0,1);
        out = result;
        if isfield(out,'figure'), out=rmfield(out,'figure'); end
        out=acsDataOnlyReport(out);
        save(result.reportMat, 'out');
    end
    [record, handle] = nhpulseServiceInternal('record', context, key, ...
        type, result.reportMat, ...
        'label', label, 'parentKeys', parentKeys, 'parentRoles', parentRoles);
    output = nhpulseServiceInternal('result', 'buildCandidateLayout', context, ...
        result, struct('layout', handle, 'records', record), config);
end

function handle = resolveRequired(context, inputs, name, type)
    if ~isstruct(inputs) || ~isfield(inputs, name) || isempty(inputs.(name))
        error('nhpulseServiceBuildCandidateLayout:MissingInput', ...
            'inputs.%s is required.', name);
    end
    handle = nhpulseServiceInternal('resolve', context, inputs.(name), ...
        'expectedType', type);
end

function handle = resolveOptional(context, inputs, name, type)
    handle = [];
    if isstruct(inputs) && isfield(inputs, name) && ~isempty(inputs.(name))
        handle = nhpulseServiceInternal('resolve', context, inputs.(name), ...
            'expectedType', type);
    end
end

function handles = resolveMany(context, inputs, name, type)
    handles = repmat(struct(), 0, 1);
    if ~isstruct(inputs) || ~isfield(inputs, name) || isempty(inputs.(name))
        return;
    end
    refs = inputs.(name);
    if ~iscell(refs), refs = num2cell(refs); end
    resolved = cell(numel(refs),1);
    for i = 1:numel(refs)
        resolved{i} = nhpulseServiceInternal('resolve', context, refs{i}, ...
            'expectedType', type);
    end
    handles = vertcat(resolved{:});
end

function value = wrapOptional(value)
    if isempty(value), value = {}; else, value = {value}; end
end

function [keys, roles] = parentInfo(handles)
    handles = handles(~cellfun(@isempty, handles));
    keys = cellfun(@(x) x.artifactKey, handles, 'UniformOutput', false);
    roles = cell(size(keys));
    for i = 1:numel(handles)
        switch handles{i}.type
            case 'nhpulse.scalpModel', roles{i} = 'placementSurface';
            case 'nhpulse.segmentation', roles{i} = 'tissueSegmentation';
            case 'nhpulse.fiducials', roles{i} = 'anatomicalLandmarks';
            otherwise, roles{i} = 'exclusion';
        end
    end
end
