function out=nhpulseInspectStimulationTarget(fileName,varargin)
% NHPULSEINSPECTSTIMULATIONTARGET Inspect saved targets without modifying them.
    p=inputParser;
    addParameter(p,'anatomyFile','',@(x) ischar(x)||isstring(x));
    parse(p,varargin{:});
    saved=load(char(fileName),'targetSelection');
    target=saved.targetSelection;
    anatomy=char(p.Results.anatomyFile);
    if isempty(anatomy)
        if isfield(target.source,'anatomyFile'), anatomy=target.source.anatomyFile;
        elseif isfield(target.source,'source') && isfield(target.source.source,'file')
            anatomy=target.source.source.file;
        elseif isfield(target.source,'file'), anatomy=target.source.file;
        else
            error('nhpulseInspectStimulationTarget:AnatomyMissing', ...
                'This target report has no anatomy path. Pass anatomyFile explicitly.');
        end
    end
    orientation='ras';
    if isfield(target,'orientationCode'), orientation=target.orientationCode; end
    out=acsLabelVolumeOrientation(anatomy,'orientationCode',orientation, ...
        'volumeLabel','Saved stimulation targets (read-only)', ...
        'initialSelectedVoxels',target.targetVoxel,'voxelSelectionMode','multiple', ...
        'selectionEditable',false,'waitForDone',false, ...
        'showFigures',true,'saveFigures',false,'verbose',false);
end
