function report=nhpulseTestCupHolder()
% Closed printable solids, dimensional scaling, notch, and output guards.
    for diameter=[6 10 8.5]
        [TR,info]=makeCupElectrodeHolder('cupDiameterMm',diameter);
        assert(isempty(freeBoundary(TR)));
        F=TR.ConnectivityList; V=TR.Points;
        E=[F(:,[1 2]);F(:,[2 3]);F(:,[3 1])];
        [~,~,groups]=unique(sort(E,2),'rows'); assert(all(accumarray(groups,1)==2));
        assert(all(accumarray(groups,2*double(E(:,1)<E(:,2))-1)==0));
        assert(sum(dot(V(F(:,1),:),cross(V(F(:,2),:),V(F(:,3),:),2),2))>0);
        assert(min(V(:,3))==0 && abs(max(V(:,3))-info.heightMm)<1e-10);
        assert(abs(info.cavityDiameterMm-(diameter+0.3))<1e-10);
        assert(info.scalpOpeningDiameterMm<diameter && info.backOpeningDiameterMm<diameter);
        assert(~info.fitValidated);
        % No triangle spans the open +X lead channel.
        y=reshape(V(F,2),size(F)); x=reshape(V(F,1),size(F));
        assert(~any(all(x>0,2)&min(y,[],2)<0&max(y,[],2)>0));
    end
    root=tempname; cleanup=onCleanup(@() remove(root));
    result=nhpulseMakeCupElectrodeHolderCoupon('outputDir',root, ...
        'showFigures',false,'saveFigures',false,'verbose',false);
    assert(isfile(result.tpeStlFile)&&isfile(result.reportMat)&&isfile(result.reportJson));
    exported=stlread(result.tpeStlFile); assert(isempty(freeBoundary(exported)));
    saved=load(result.reportMat); assert(~isfield(saved.out,'figure'));
    decoded=jsondecode(fileread(result.reportJson)); assert(decoded.geometry.options.cupDiameterMm==6);
    expect(@() nhpulseMakeCupElectrodeHolderCoupon('outputDir',root, ...
        'showFigures',false,'saveFigures',false),'nhpulseMakeCupElectrodeHolderCoupon:OutputExists');
    expect(@() makeCupElectrodeHolder('wireSlotWidthMm',100),'makeCupElectrodeHolder:InvalidFit');
    [original,originalInfo]=makeCupElectrodeHolder('cupDiameterMm',10);
    reinforced=nhpulseMakeCupElectrodeHolderCoupon('preset','reinforced10', ...
        'outputDir',root,'showFigures',false,'saveFigures',false,'verbose',false);
    g=reinforced.geometry;
    assert(strcmp(reinforced.preset,'reinforced10'));
    assert(g.options.cupDiameterMm==10 && g.cavityDiameterMm==originalInfo.cavityDiameterMm);
    assert(isequal(g.cupCavityZRangeMm,originalInfo.cupCavityZRangeMm));
    assert(g.scalpOpeningDiameterMm==5 && abs(g.backOpeningDiameterMm-6.7)<1e-12);
    assert(g.backDeckThicknessMm==2*originalInfo.backDeckThicknessMm);
    assert(g.options.wallThicknessMm==2 && g.heightMm==3);
    assert(abs(g.wireSlotAngularWidthDeg-originalInfo.wireSlotAngularWidthDeg)<1e-12);
    assert(abs(g.wireSlotWidthAtCavityMm-originalInfo.wireSlotWidthAtCavityMm)<1e-12);
    assert(isempty(freeBoundary(reinforced.mesh)));
    assert(volume(reinforced.mesh)>volume(original));
    F=reinforced.mesh.ConnectivityList;
    E=[F(:,[1 2]);F(:,[2 3]);F(:,[3 1])];
    [~,~,groups]=unique(sort(E,2),'rows');
    assert(all(accumarray(groups,1)==2) && all(accumarray(groups,2*double(E(:,1)<E(:,2))-1)==0));
    [turned,turnedInfo]=makeCupElectrodeHolder('cupDiameterMm',10,'wireExitAngleDeg',90);
    assert(norm(turnedInfo.leadExitDirection-[0 1 0])<1e-12);
    R=[0 -1 0;1 0 0;0 0 1];
    assert(max(vecnorm(turned.Points-original.Points*R',2,2))<1e-12);
    override=nhpulseMakeCupElectrodeHolderCoupon('preset','reinforced10', ...
        'backDeckThicknessMm',1.2,'tag','override','outputDir',root, ...
        'showFigures',false,'saveFigures',false,'verbose',false);
    assert(override.geometry.backDeckThicknessMm==1.2);
    legacyOverride=nhpulseMakeCupElectrodeHolderCoupon('preset','reinforced10', ...
        'retentionOverlapMm',1,'backOverlapMm',2,'tag','overlap_override','outputDir',root, ...
        'showFigures',false,'saveFigures',false,'verbose',false);
    assert(legacyOverride.geometry.scalpOpeningDiameterMm==8 && legacyOverride.geometry.backOpeningDiameterMm==6);
    expect(@() makeCupElectrodeHolder('cupDiameterMm',10,'scalpOpeningDiameterMm',11), ...
        'makeCupElectrodeHolder:InvalidFit');
    report=struct('passed',true);
end
function v=volume(TR)
    F=TR.ConnectivityList; V=TR.Points;
    v=sum(dot(V(F(:,1),:),cross(V(F(:,2),:),V(F(:,3),:),2),2))/6;
end
function expect(call,id)
    caught=false;
    try
        call();
    catch err
        assert(strcmp(err.identifier,id),'Unexpected error: %s',err.message); caught=true;
    end
    assert(caught);
end
function remove(root), if isfolder(root), rmdir(root,'s'); end; end
