function report=nhpulseTestWireRouting()
% Segment collisions, keepout detours, notch corridors, and blocked leads.
    polygon=[-2 -2;2 -2;2 2;-2 2]; obs=struct('polygonsXY',{{polygon}});
    d=wireRouteClearance([-5 0 50;-5 4 0;-5 2 0],[5 0 50;5 4 0;5 2 0],obs);
    assert(d(1)==0&&abs(d(2)-2)<1e-12&&d(3)==0);
    s=struct('sphereCentersMm',[0 0 0],'sphereRadiiMm',1);
    assert(wireRouteClearance([-5 0 0],[5 0 0],s)==-1);
    [x,y]=meshgrid(-40:2:40,-35:2:35); V=[x(:),y(:),zeros(numel(x),1)];
    TR=triangulation(delaunay(V(:,1),V(:,2)),V);
    sites=[-24 20 0;24 20 0];
    keepout=[-8 -3;8 -3;8 8;-8 8]; obstacles=struct('polygonsXY',{{keepout}});
    args={'bedMarginMm',0,'boundaryMarginMm',1,'holderRadiusMm',3, ...
        'holderHeightMm',2,'wireDiameterMm',1,'bundleDiameterMm',2,'clearanceMm',1, ...
        'straightLeadLengthMm',3,'exitPointMm',[0 -24 0],'obstacles',obstacles};
    plan=planScalpWireRoutes(TR,sites,args{:});
    assert(plan.passed&&numel(plan.routes)==2);
    for k=1:2
        r=plan.routes(k); assert(strcmp(r.status,'routed'));
        assert(abs(dot(r.leadExitDirectionMm,r.surfaceNormalMm))<1e-12);
        assert(norm(r.leadExitDirectionMm)>0.99);
        assert(all(wireRouteClearance(r.wireCenterlineMm(1:end-1,:),r.wireCenterlineMm(2:end,:),obstacles)>=plan.routingClearanceRadiusMm-1e-8));
        assert(norm(r.wireCenterlineMm(end,:)-plan.exitWirePointMm)<1e-10);
    end
    % Direct aiming is blocked, but a portal angled around the implant works.
    blockedAim=planScalpWireRoutes(TR,[-20 0 0], 'bedMarginMm',0, ...
        'holderRadiusMm',3,'holderHeightMm',2,'bundleDiameterMm',1, ...
        'clearanceMm',0.5,'exitPointMm',[20 0 0],'obstacles',obs);
    assert(blockedAim.passed&&blockedAim.routes.directToExitBlocked);
    assert(abs(blockedAim.routes.leadExitDirectionMm(2))>0.01);
    % A wall splits the scalp: no unsafe fallback crosses it.
    wall=struct('polygonsXY',{{[-2 -100;2 -100;2 100;-2 100]}});
    unreachable=planScalpWireRoutes(TR,[-24 0 0],'bedMarginMm',0,'holderRadiusMm',3, ...
        'exitPointMm',[24 0 0],'obstacles',wall);
    assert(~unreachable.passed&&strcmp(unreachable.routes.status,'unroutable'));
    assert(all(isnan(unreachable.routes.leadExitDirectionMm)));
    assert(isempty(unreachable.routes.wireCenterlineMm));
    % Clearance starts at the actual notch rim, not a fictitious wire inside
    % the holder. A nearby obstacle behind it need not block an outward lead.
    behind=struct('sphereCentersMm',[-21.5 0 1.25],'sphereRadiiMm',1);
    outward=planScalpWireRoutes(TR,[-20 0 0],'bedMarginMm',0, ...
        'holderRadiusMm',3,'bundleDiameterMm',1,'clearanceMm',0.5, ...
        'exitPointMm',[20 0 0],'obstacles',behind);
    assert(outward.passed);
    assert(wireRouteClearance([-20 0 1.25],[-20 0 1.25],behind)<outward.routingClearanceRadiusMm);
    % Auto exit moves away from a midline obstruction while staying posterior.
    auto=planScalpWireRoutes(TR,sites,'bedMarginMm',0,'holderRadiusMm',3,'holderHeightMm',2, ...
        'obstacles',struct('polygonsXY',{{[-5 -22;5 -22;5 -5;-5 -5]}}));
    assert(auto.passed && auto.exitPointMm(2)<0);
    assert(wireRouteClearance(auto.exitWirePointMm,auto.exitWirePointMm,auto.obstacles)>=auto.routingClearanceRadiusMm);
    % Identical inputs give deterministic plans, without consuming RNG state.
    before=rng; repeat=planScalpWireRoutes(TR,sites,args{:});
    assert(isequaln(plan,repeat)&&isequal(rng,before));
    % Painted points block their local neighborhood, without projecting a hull.
    painted=find(V(:,1)==0 & V(:,2)>-8 & V(:,2)<8);
    paint=planScalpWireRoutes(TR,sites,args{:},'excludedVertices',painted);
    assert(paint.passed);
    assert(~any(ismember(vertcat(paint.routes.pathVertexInd),painted)));
    sourcePaint=planScalpWireRoutes(TR,sites,args{:},'excludedVertices',plan.routes(1).surfaceVertex);
    assert(strcmp(sourcePaint.routes(1).status,'unroutable'));
    % Planned yaw changes only rotation about the holder bore; compensate a
    % template whose notch was already rotated away from its local +X axis.
    template=triangulation([1 2 3;1 4 2;2 4 3;3 4 1],[0 0 0;1 0 0;0 1 0;0 0 3]);
    directions=vertcat(plan.routes.leadExitDirectionMm);
    [legacy,top,bottom]=placeElectrodeArrayOnSurface(TR,template,sites,0);
    [empty,~,~]=placeElectrodeArrayOnSurface(TR,template,sites,0,'LeadExitDirectionsMm',[]);
    assert(isequal(legacy.Points,empty.Points));
    for theta=[0 90 -35]
        [~,t,b,info]=placeElectrodeArrayOnSurface(TR,template,sites,0, ...
            'LeadExitDirectionsMm',directions,'ReferenceLeadExitAngleDeg',theta);
        assert(norm(t-top)<1e-10&&norm(b-bottom)<1e-10);
        for k=1:2
            actual=info(k).placementRotation*[cosd(theta);sind(theta);0];
            assert(norm(actual'-directions(k,:))<1e-10);
        end
    end
    report=struct('passed',true);
end
