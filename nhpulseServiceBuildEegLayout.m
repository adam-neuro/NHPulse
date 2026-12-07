function output = nhpulseServiceBuildEegLayout(context, inputs, config)
% NHPULSESERVICEBUILDEEGLAYOUT Place EEG sites without a tES target or solve.
% inputs: anatomy, segmentation, scalp; optional anatomicalExclusion and
% implantExclusions. The result is a final layout usable by retention and
% manufacturing services. No candidate montage or lead field is required.
    if nargin < 3, config = struct(); end
    config.layoutKind = 'eegOnly';
    if ~isfield(config,'artifactKey'), config.artifactKey = 'combined-layout'; end
    if ~isfield(config,'outputFile')
        config.outputFile = nhpulseServiceInternal('outputPath',context, ...
            'layout','eeg_customLocations');
    end
    output = nhpulseServiceBuildCandidateLayout(context, inputs, config);
    output.stage = 'buildEegLayout';
end
