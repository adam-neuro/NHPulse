function report=nhpulseTestCombinedLayoutSeparation()
% Exercise changed selected tES subsets while reusing one EEG output location.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    smoke=nhpulseRunSyntheticSmokeTest(root,'showFigures',false,'saveFigures',false,'verbose',false);
    context=nhpulseCreateProjectContext(root,'nhpulse-synthetic-smoke');
    candidate=nhpulseServiceBuildCandidateLayout(context, ...
        struct('anatomy','anatomy','segmentation','segmentation','scalp','full-head-scalp'), ...
        struct('nElectrodes',8,'showFigures',false,'saveFigures',false,'verbose',false,'force',true));
    layout=candidate.result;
    % Existing projects can carry this legacy mode into EEG assembly.
    layout.targetOptions.placementMode='footprintCvt';
    subsets=[1 2 3 4; 5 6 7 8; 1 3 5 7; 2 4 6 8; 1 2 7 8; 3 4 5 6];
    minimum=zeros(size(subsets,1),1);
    for i=1:size(subsets,1)
        sparse=struct('selectedNames',{layout.names(subsets(i,:))},'selectedCurrentsMa',[1;1;-1;-1]);
        combined=acsAssembleTesEegCapMakerLayout(layout,sparse,'nTes',4,'nEeg',4, ...
            'skinCacheFile',smoke.scalp.cacheFile,'outputFile',fullfile(root,'combined'), ...
            'forceLayout',true,'showFigures',false,'saveFigures',false,'verbose',false);
        tes=combined.layoutCoordinatesMm(1:4,:); eeg=combined.layoutCoordinatesMm(5:8,:);
        distance=pdist2(tes,eeg); minimum(i)=min(distance(:));
        fprintf('Selected %s: minimum tES/EEG distance %.6g mm\n',mat2str(subsets(i,:)),minimum(i));
        assert(minimum(i)>=12-1e-6,'Combined layout violates the 12 mm tES exclusion.');
    end
    sparse=struct('selectedNames',{layout.names(1:4)},'selectedCurrentsMa',[1;1;-1;-1]);
    rejected=false;
    try
        acsAssembleTesEegCapMakerLayout(layout,sparse,'nTes',4,'nEeg',4, ...
            'skinCacheFile',smoke.scalp.cacheFile,'outputFile',fullfile(root,'invalid'), ...
            'eegTargetOptions',struct('manualTargetsMm',layout.layoutCoordinatesMm(1:4,:)), ...
            'forceLayout',true,'showFigures',false,'saveFigures',false,'verbose',false);
    catch err
        if ~strcmp(err.identifier,'acsAssembleTesEegCapMakerLayout:TesEegOverlap'), rethrow(err); end
        rejected=true;
    end
    assert(rejected,'An overlapping manual EEG layout must be rejected.');
    assert(isfile(fullfile(root,'invalid_separationDiagnostics.mat')));
    report=struct('passed',true,'minimumDistancesMm',minimum);
end
