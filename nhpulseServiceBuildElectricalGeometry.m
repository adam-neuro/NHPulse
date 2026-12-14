function output=nhpulseServiceBuildElectricalGeometry(context,inputs,config)
% NHPULSESERVICEBUILDELECTRICALGEOMETRY Rebuild labels from the shared scalp.
% Retain the original segmentation as an immutable input, and register derived
% labels separately. Titanium composition uses the existing surface-label engine.
    if nargin<3, config=struct(); end
    parents={};
    anatomy=resolve('anatomy','nhpulse.anatomy');
    segmentation=resolve('segmentation','nhpulse.segmentation');
    reference=resolve('referenceScalp','nhpulse.scalpModel');
    scalp=resolve('scalp','nhpulse.scalpModel');
    bundleFile=nhpulseServiceInternal('outputPath',context,'model','surfaceBundle.mat');
    labelFile=nhpulseServiceInternal('outputPath',context,'model','modelLabels.nii');
    common={'force',field(config,'force',true),'showFigures',field(config,'showFigures',true), ...
        'saveFigures',field(config,'saveFigures',true),'verbose',true};
    extras={};
    if isfield(inputs,'implant') && ~isempty(inputs.implant)
        implant=resolve('implant','nhpulse.implantPlacement');
        printable=resolve('printableScalp','nhpulse.scalpModel');
        extras={'headpostPlacementFile',implant.path,'headpostSkinCacheFile',printable.path};
    end
    source=struct('roastReady',struct('t1File',anatomy.path,'maskFile',segmentation.path));
    args=nhpulseServiceInternal('options',field(config,'bundleOptions',struct()));
    acsReportOperationProgress('Building the morphed whole-skin shell in the MRI voxel frame...');
    bundle=acsBuildRoastSurfaceBundle(source,args{:},common{:},extras{:}, ...
        'referenceScalpSkinCacheFile',reference.path,'referenceScalpMeshStage','stableHead', ...
        'scalpSkinCacheFile',scalp.path,'scalpMeshStage','stableHead','outputFile',bundleFile);
    [bundleRecord,bundleHandle]=nhpulseServiceInternal('record',context,'electrical-surface-bundle', ...
        'nhpulse.surfaceBundle',bundleFile,'parentKeys',parents,'label','Electrical tissue surfaces');
    args=nhpulseServiceInternal('options',field(config,'engineOptions',struct()));
    acsReportOperationProgress('Voxelizing the skin shell and composing tissue labels. This can take several minutes...');
    result=acsMakeRoastLabelsFromSurfaceBundle(bundle,args{:},common{:}, ...
        'baseMaskFile',segmentation.path,'t1File',anatomy.path,'outputFile',labelFile, ...
        'applySkin',true,'applyTitanium',~isempty(extras));
    if ~isempty(extras) && isempty(result.extraTissues)
        error('nhpulseServiceBuildElectricalGeometry:NoTitaniumVoxels', ...
            'No titanium voxels were written. Check the implant pose and spatial alignment before solving, or disable implants in Design choices.');
    end
    metadata=struct('extraTissues',result.extraTissues,'conductivities',result.conductivities, ...
        'includeImplants',~isempty(extras));
    [labelRecord,labelHandle]=nhpulseServiceInternal('record',context,'model-segmentation', ...
        'nhpulse.segmentation',result.maskFile,'parentKeys',{bundleHandle.artifactKey}, ...
        'label','Warped-scalp electrical labels','metadata',metadata);
    output=nhpulseServiceInternal('result','electricalGeometry',context,result, ...
        struct('segmentation',labelHandle,'bundle',bundleHandle,'records',[bundleRecord;labelRecord]),config);
    function h=resolve(name,type)
        h=nhpulseServiceInternal('resolve',context,inputs.(name),'expectedType',type);
        parents{end+1}=h.artifactKey;
    end
end
function value=field(S,key,fallback), value=nhpulseServiceInternal('field',S,key,fallback); end
