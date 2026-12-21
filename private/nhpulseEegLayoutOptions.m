function [targetOptions,fiducials]=nhpulseEegLayoutOptions(context,inputs,config,scalp,targetOptions)
% Resolve optional anatomical EEG placement without assuming printer axes.
    fiducials=[];
    if ~isfield(config,'eegPlacementMode') || isempty(config.eegPlacementMode), return; end
    mode=validatestring(config.eegPlacementMode,{'uniform','symmetric','landmark1020'});
    if strcmp(mode,'uniform')
        targetOptions.placementMode='surfaceVoronoi'; targetOptions.preferSymmetry=false;
        return;
    end
    if strcmp(mode,'symmetric'), targetOptions.placementMode='surfaceSymmetric';
    else, targetOptions.placementMode='landmark1020'; end
    if isfield(config,'eegMidlineCount')
        value=config.eegMidlineCount;
        validateattributes(value,{'numeric'},{'scalar','integer','>=',-1,'finite'});
        if value>=0, targetOptions.eegMidlineCount=value; end
    end
    if isfield(config,'eeg1020Labels') && ~isempty(config.eeg1020Labels)
        labels=config.eeg1020Labels;
        if ischar(labels)||isstring(labels), labels=regexp(strtrim(char(labels)),'[,;\s]+','split'); end
        labels=labels(~cellfun(@isempty,labels));
        targetOptions.eeg1020Labels=labels;
    end
    if isfield(config,'symmetryToleranceMm'), targetOptions.maxMirrorSnapMM=config.symmetryToleranceMm; end
    if isfield(config,'maxLandmarkDisplacementMm'), targetOptions.maxLandmarkDisplacementMm=config.maxLandmarkDisplacementMm; end
    if isfield(targetOptions,'anatomicalLandmarksMm') && ~isempty(targetOptions.anatomicalLandmarksMm), return; end
    if strcmp(mode,'symmetric') && all(isfield(targetOptions,{'symmetryPlanePointMm','symmetryPlaneNormalMm'})), return; end
    if ~isfield(inputs,'fiducials') || isempty(inputs.fiducials)
        error('nhpulseEegLayout:MissingFiducials', ...
            'Select Nas, Ini, Lpa and Rpa in the Fiducials stage before using anatomical EEG placement. Uniform coverage needs no fiducials.');
    end
    fiducials=nhpulseServiceInternal('resolve',context,inputs.fiducials,'expectedType','nhpulse.fiducials');
    value=nhpulseServiceInternal('loadValue',fiducials);
    if ~all(isfield(value,{'labels','coordinatesMm','source'})) || ~isfield(value.source,'file')
        error('nhpulseEegLayout:BadFiducials','Reselect model fiducials with a recorded scalp source and coordinate frame.');
    end
    source=acsLoadDataReport(value.source.file); target=acsLoadDataReport(scalp.path);
    frame='';
    if isfield(value.source,'coordinateFrame'), frame=char(value.source.coordinateFrame); end
    if isempty(frame) && isfield(source,'meta') && isfield(source.meta,'fiducialHead') && ...
            isfield(source.meta.fiducialHead,'coordinateFrame')
        frame=char(source.meta.fiducialHead.coordinateFrame);
    end
    points=double(value.coordinatesMm);
    if size(points,2)~=3 || size(points,1)~=numel(value.labels)
        error('nhpulseEegLayout:BadFiducials','Fiducial coordinate rows must match their labels.');
    end
    if strcmp(frame,'capMakerPrintMm')
        requireMeta(source); points=affine(source.meta.print.T_print2world,points);
        points=(source.meta.align.R\points')';
    elseif ~strcmp(frame,'capMakerPreCropWorldMm')
        error('nhpulseEegLayout:UnknownFrame','Fiducial frame is missing or unsupported (%s). Reselect fiducials; coordinates will not be guessed.',frame);
    end
    requireMeta(target);
    points=affine(target.meta.print.T_world2print,(target.meta.align.R*points')');
    wanted={'Nas','Ini','Lpa','Rpa'}; aliases={{'nas','nasion'},{'ini','inion'},{'lpa','leftpreauricular'},{'rpa','rightpreauricular'}};
    labels=lower(string(value.labels(:))); L=struct();
    for k=1:4
        row=find(ismember(labels,aliases{k}),1);
        if isempty(row) || any(~isfinite(points(row,:)))
            error('nhpulseEegLayout:MissingFiducials','Select the missing %s landmark before anatomical EEG placement.',wanted{k});
        end
        L.(wanted{k})=points(row,:);
    end
    targetOptions.anatomicalLandmarksMm=L;
    targetOptions.eegLandmarkSourceFile=fiducials.path;
    if isfield(target,'TRfiducialHead')
        targetOptions.eegReferenceSurface=target.TRfiducialHead;
    end
end
function requireMeta(S)
    if ~isfield(S,'meta') || ~isfield(S.meta,'align') || ~isfield(S.meta.align,'R') || ...
            ~isfield(S.meta,'print') || ~all(isfield(S.meta.print,{'T_print2world','T_world2print'}))
        error('nhpulseEegLayout:MissingTransform','Scalp cache lacks the crop/print transforms needed to align EEG landmarks.');
    end
end
function P=affine(T,P)
    H=[P,ones(size(P,1),1)]*double(T)'; P=H(:,1:3);
end
