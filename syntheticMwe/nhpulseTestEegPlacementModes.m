function report=nhpulseTestEegPlacementModes()
% Anatomical frame, hard pairing, legal placement and template diagnostics.
    [x,y]=meshgrid(-20:2:20); keep=x.^2+y.^2<=400;
    V=[x(keep),y(keep),sqrt(max(0,400-x(keep).^2-y(keep).^2))];
    TR=triangulation(delaunay(V(:,1),V(:,2)),V);
    L=struct('Nas',[0 20 0],'Ini',[0 -20 0],'Lpa',[-20 0 0],'Rpa',[20 0 0]);
    opts=struct('placementMode','surfaceSymmetric','anatomicalLandmarksMm',L, ...
        'edgeMarginMM',0,'bedMarginMM',0,'headpostRadius',0, ...
        'maxMirrorSnapMM',0.01,'eegRefineIterations',3,'midlineToleranceMm',0.1);
    [points,rows,info]=autoElectrodeTargets(TR,8,opts);
    assert(numel(unique(rows))==8 && size(info.symmetryPairs,1)==4);
    assert(all(info.mirrorSnapMM<1e-8));
    assert(isequal(info.P2D,points(:,1:2)));
    assert(isequal(info.symmetryPairs,rows(info.symmetryChannelPairs)));
    assert(all(info.eligibleMask(rows)) && all(isfinite(info.nearestNeighborGeodesicMM)));
    assert(all(info.nearestNeighborGeodesicMM>0));
    plain=struct('Points',V,'ConnectivityList',TR.ConnectivityList);
    [plainPoints]=autoElectrodeTargets(plain,8,opts); assert(isequal(plainPoints,points));
    coarse=V(~(V(:,1)<0 & mod(V(:,2),4)==2),:);
    uneven=triangulation(delaunay(coarse(:,1),coarse(:,2)),coarse);
    relaxed=opts; relaxed.maxMirrorSnapMM=2.1;
    [~,coarseRows,coarseInfo]=autoElectrodeTargets(uneven,8,relaxed);
    assert(numel(unique(coarseRows))==8 && all(coarseInfo.mirrorSnapMM<=2.1));
    theta=0.6; R=[cos(theta) -sin(theta) 0;sin(theta) cos(theta) 0;0 0 1]; shift=[7 -4 0];
    transformed=triangulation(TR.ConnectivityList,V*R'+shift);
    rotated=opts;
    for name=fieldnames(L)', rotated.anatomicalLandmarksMm.(name{1})=L.(name{1})*R'+shift; end
    [other,~,diagnostics]=autoElectrodeTargets(transformed,8,rotated);
    assert(all(diagnostics.mirrorSnapMM<1e-8));
    assert(abs(abs(dot(diagnostics.symmetryPlaneNormalMm,[1 0 0]*R'))-1)<1e-8);
    assert(max(min(pdist2(other,points*R'+shift),[],2))<1e-6);
    excluded=opts; excluded.customExclusionVertexInd=find(V(:,1)<0);
    expect(@() autoElectrodeTargets(TR,8,excluded),'eegAnatomicalTargets:SymmetryInfeasible');
    odd=opts; odd.eegMidlineCount=1;
    [p,~,diag]=autoElectrodeTargets(TR,9,odd); assert(abs(p(1,1))<1e-8 && size(diag.symmetryPairs,1)==4);
    landmark=opts; landmark.placementMode='landmark1020'; landmark.eegReferenceSurface=TR;
    landmark.maxLandmarkDisplacementMm=10; landmark.landmarkWarnDistanceMm=inf;
    [~,selected,diag]=autoElectrodeTargets(TR,8,landmark);
    assert(numel(unique(selected))==8 && numel(unique(diag.siteLabels))==8);
    assert(all(diag.landmarkDisplacementMm<=10)); assert(~diag.isHuman1020Standard);
    landmark.eeg1020Labels={'Fz','Cz','Pz'};
    [p,~,diag]=autoElectrodeTargets(TR,3,landmark);
    assert(isequal(diag.siteLabels,{'Fz';'Cz';'Pz'}) && all(abs(p(:,1))<=0.1));
    expect(@() autoElectrodeTargets(TR,20,rmfield(landmark,'eeg1020Labels')),'eegAnatomicalTargets:ChannelCount');
    bad=rmfield(opts,'anatomicalLandmarksMm');
    expect(@() autoElectrodeTargets(TR,8,bad),'eegAnatomicalTargets:MissingLandmarks');
    uniform=opts; uniform.placementMode='surfaceVoronoi'; uniform.voronoiIterations=2;
    [~,selected]=autoElectrodeTargets(TR,8,uniform); assert(numel(unique(selected))==8);
    report=struct('passed',true);
end
function expect(call,id)
    caught=false;
    try
        call();
    catch err
        assert(strcmp(err.identifier,id),'Unexpected error: %s',err.message); caught=true;
    end
    assert(caught,'Expected explicit placement rejection.');
end
