function plan=planScalpWireRoutes(TR,sites,varargin)
% PLANSCALPWIREROUTES Noninteractive, obstacle-aware EEG lead centerlines.
% Sites are N-by-3 in mesh millimeters. Routes use MATLAB weighted graph
% shortest paths. Notch direction follows a checked tangent launch corridor.
% No cable packing, bend-radius, noise, or physical-fit guarantee is implied.
    if ~isa(TR,'triangulation'), TR=triangulation(TR.ConnectivityList,TR.Points); end
    validateattributes(sites,{'numeric'},{'2d','ncols',3,'finite','real','nonempty'});
    p=inputParser;
    addParameter(p,'names',{},@(x) iscell(x)||isstring(x));
    addParameter(p,'obstacles',struct(),@isstruct);
    addParameter(p,'excludedVertices',[],@(x) isnumeric(x)||islogical(x));
    addParameter(p,'otherHolderCentersMm',zeros(0,3),@points);
    addParameter(p,'otherHolderRadiiMm',[],@(x) isnumeric(x)&&all(isfinite(x(:)))&&all(x(:)>0));
    addParameter(p,'holderRadiusMm',7.15,@positive);
    addParameter(p,'holderHeightMm',3,@positive);
    addParameter(p,'wireDiameterMm',1.2,@positive);
    addParameter(p,'bundleDiameterMm',[],@(x) isempty(x)||positive(x));
    addParameter(p,'clearanceMm',1,@nonnegative);
    addParameter(p,'wireLiftMm',3,@positive);
    addParameter(p,'notchHeightMm',1.25,@nonnegative);
    addParameter(p,'straightLeadLengthMm',3,@positive);
    addParameter(p,'maxSiteSnapMm',3,@nonnegative);
    addParameter(p,'bedMarginMm',1,@nonnegative);
    addParameter(p,'boundaryMarginMm',1,@nonnegative);
    addParameter(p,'minNormalUpDot',0,@(x) scalar(x)&&abs(x)<=1);
    addParameter(p,'exitPointMm',[],@(x) isempty(x)||(points(x)&&size(x,1)==1));
    addParameter(p,'maxExitSnapMm',10,@nonnegative);
    addParameter(p,'anteriorAxisMm',[0 1 0],@axisVector);
    addParameter(p,'lateralAxisMm',[1 0 0],@axisVector);
    addParameter(p,'superiorAxisMm',[0 0 1],@axisVector);
    addParameter(p,'midlinePointMm',[],@(x) isempty(x)||(points(x)&&size(x,1)==1));
    addParameter(p,'parietalFraction',0.3,@(x) scalar(x)&&x>0&&x<1);
    addParameter(p,'siteNormalsMm',[],@(x) isempty(x)||points(x));
    addParameter(p,'verbose',false,@(x) islogical(x)&&isscalar(x));
    parse(p,varargin{:}); s=p.Results;
    V=double(TR.Points); n=size(V,1); count=size(sites,1);
    names=cellstr(s.names(:));
    if isempty(names), names=arrayfun(@(k) sprintf('EEG%d',k),(1:count)','UniformOutput',false); end
    if numel(names)~=count || numel(unique(names))~=count, error('planScalpWireRoutes:Names','Names must be unique and match sites.'); end
    if ~isempty(s.siteNormalsMm), validateattributes(s.siteNormalsMm,{'numeric'},{'2d','ncols',3}); end
    if ~isempty(s.siteNormalsMm) && size(s.siteNormalsMm,1)~=count
        error('planScalpWireRoutes:Normals','siteNormalsMm must match sites.');
    end
    ap=unit(s.anteriorAxisMm); lr=unit(s.lateralAxisMm); up=unit(s.superiorAxisMm);
    if max(abs([dot(ap,lr),dot(ap,up),dot(lr,up)]))>1e-5
        error('planScalpWireRoutes:Axes','Routing axes must be orthogonal unit directions.');
    end
    if isempty(s.bundleDiameterMm), s.bundleDiameterMm=s.wireDiameterMm*sqrt(count); end
    radius=max(s.wireDiameterMm,s.bundleDiameterMm)/2+s.clearanceMm;
    s.wireLiftMm=max(s.wireLiftMm,s.wireDiameterMm/2);
    obs=normalizeObstacles(s.obstacles);
    E=edges(TR); lengths=vecnorm(V(E(:,1),:)-V(E(:,2),:),2,2);
    spacing=median(lengths(lengths>eps));
    if isempty(spacing), error('planScalpWireRoutes:Surface','Routing mesh has no usable edges.'); end
    Gfull=graph(E(:,1),E(:,2),max(lengths,eps),n);
    normals=vertexNormal(TR); normals=normalizeRows(normals);
    radial=V-mean(V,1); agreement=sum(normals.*radial,2);
    if median(agreement(isfinite(agreement)))<0, normals=-normals; end
    eligible=all(isfinite(normals),2) & vecnorm(normals,2,2)>0.5 & normals*up'>=s.minNormalUpDot & ...
        V(:,3)>=min(V(:,3))+s.bedMarginMm;
    rim=unique(freeBoundary(TR)); rim=rim(:);
    if ~isempty(rim) && s.boundaryMarginMm>0
        rooted=addnode(Gfull,1); rooted=addedge(rooted,n+1,rim,eps*ones(numel(rim),1));
        eligible=eligible & distances(rooted,n+1,1:n)'>=s.boundaryMarginMm;
    end
    excluded=s.excludedVertices;
    if islogical(excluded)
        if numel(excluded)~=n, error('planScalpWireRoutes:ExcludedVertices','Logical exclusion mask must match the mesh.'); end
        excluded=find(excluded);
    end
    if ~isempty(excluded), validateattributes(excluded,{'numeric'},{'vector','integer','>=',1,'<=',n}); end
    eligible(excluded)=false;
    if ~isempty(excluded)
        obs.sphereCentersMm=[obs.sphereCentersMm;V(excluded,:)+s.wireLiftMm*normals(excluded,:)];
        obs.sphereRadiiMm=[obs.sphereRadiiMm;zeros(numel(excluded),1)];
    end
    sourceRows=zeros(count,1); snap=zeros(count,1); sourceNormals=zeros(count,3);
    for k=1:count
        [snap(k),sourceRows(k)]=min(vecnorm(V-sites(k,:),2,2));
        sourceNormals(k,:)=normals(sourceRows(k),:);
        if ~isempty(s.siteNormalsMm), sourceNormals(k,:)=unit(s.siteNormalsMm(k,:)); end
    end
    starts=V(sourceRows,:);
    holderR=s.holderRadiusMm+s.holderHeightMm*vecnorm(sourceNormals(:,1:2),2,2);
    allCenters=[starts;s.otherHolderCentersMm];
    extraR=double(s.otherHolderRadiiMm(:));
    if size(s.otherHolderCentersMm,1)>0 && isempty(extraR), extraR=repmat(s.holderRadiusMm+s.holderHeightMm,size(s.otherHolderCentersMm,1),1); end
    if numel(extraR)~=size(s.otherHolderCentersMm,1), error('planScalpWireRoutes:OtherHolders','Other holder radii must match centers.'); end
    allR=[holderR;extraR]; globalObs=obs;
    globalObs.cylinderCentersMm=[obs.cylinderCentersMm;allCenters(:,1:2)];
    globalObs.cylinderRadiiMm=[obs.cylinderRadiiMm;allR];
    elevated=V+s.wireLiftMm*normals;
    vertexClear=wireRouteClearance(elevated,elevated,globalObs);
    legal=eligible & vertexClear>=radius;
    edgeClear=wireRouteClearance(elevated(E(:,1),:),elevated(E(:,2),:),globalObs);
    use=legal(E(:,1)) & legal(E(:,2)) & edgeClear>=radius;
    G=graph(E(use,1),E(use,2),max(lengths(use),eps),n);
    legal=legal & degree(G)>0;
    if ~any(legal), error('planScalpWireRoutes:NoSafeExit','No usable routing corridor remains after holder and obstacle clearance.'); end
    components=conncomp(G); pools=cell(count,1); componentCoverage=zeros(1,max(components));
    for k=1:count
        delta=V-starts(k,:); tangent=delta-(delta*sourceNormals(k,:)')*sourceNormals(k,:);
        r=vecnorm(tangent,2,2);
        pools{k}=find(legal & r>=s.holderRadiusMm+radius+0.1 & ...
            r<=s.holderRadiusMm+radius+max(s.straightLeadLengthMm,2*spacing)+spacing & ...
            vecnorm(delta,2,2)<=s.holderRadiusMm+radius+max(s.straightLeadLengthMm,2*spacing)+2*spacing);
        c=unique(components(pools{k})); componentCoverage(c)=componentCoverage(c)+1;
    end
    origin=s.midlinePointMm;
    if isempty(origin), origin=0.5*(min(V,[],1)+max(V,[],1)); end
    posterior=(V-origin)*ap'; lateral=(V-origin)*lr'; height=(V-origin)*up';
    rows=find(eligible); span=max(posterior(rows))-min(posterior(rows));
    targetAP=min(posterior(rows))+s.parietalFraction*span;
    width=max(lateral(rows))-min(lateral(rows));
    score=(lateral/max(0.1*width,eps)).^2+((posterior-targetAP)/max(0.15*span,eps)).^2+ ...
        0.3*((max(height(rows))-height)/max(rangeLocal(height(rows)),eps)).^2;
    [~,index]=min(score(rows)); desired=V(rows(index),:);
    if isempty(s.exitPointMm)
        bestCoverage=max(componentCoverage); candidateComponents=find(componentCoverage==bestCoverage);
        candidates=find(legal & ismember(components(:),candidateComponents));
        [~,index]=min(score(candidates)); exitRow=candidates(index); exitMode='parietalMidlineHeuristic';
    else
        candidates=find(legal); [exitSnap,index]=min(vecnorm(V(candidates,:)-s.exitPointMm,2,2));
        if exitSnap>s.maxExitSnapMm, error('planScalpWireRoutes:ExitSnap','Requested exit is more than %g mm from any clear corridor.',s.maxExitSnapMm); end
        exitRow=candidates(index); desired=s.exitPointMm; exitMode='explicit';
    end
    D=distances(G,exitRow,1:n)';
    routes=repmat(emptyRoute(),count,1);
    for k=1:count
        item=emptyRoute(); item.name=names{k}; item.surfaceVertex=sourceRows(k);
        item.surfacePointMm=starts(k,:); item.surfaceNormalMm=sourceNormals(k,:); item.siteSnapMm=snap(k);
        if snap(k)>s.maxSiteSnapMm
            item.reason='Finalized site is too far from this routing mesh.'; routes(k)=item; continue;
        end
        if ~eligible(sourceRows(k))
            item.reason='Holder origin is outside the allowed scalp routing region.'; routes(k)=item; continue;
        end
        if norm(sourceNormals(k,:))<0.5
            item.reason='Holder site has no valid surface normal.'; routes(k)=item; continue;
        end
        ownObs=obs; others=setdiff((1:numel(allR))',k);
        ownObs.cylinderCentersMm=[obs.cylinderCentersMm;allCenters(others,1:2)];
        ownObs.cylinderRadiiMm=[obs.cylinderRadiiMm;allR(others)];
        center=starts(k,:)+s.notchHeightMm*sourceNormals(k,:);
        pool=pools{k}; pool=pool(isfinite(D(pool)));
        if isempty(pool), item.reason='No reachable launch portal outside the holder.'; routes(k)=item; continue; end
        delta=V(pool,:)-starts(k,:); tangent=delta-(delta*sourceNormals(k,:)')*sourceNormals(k,:);
        distance=vecnorm(tangent,2,2); direction=tangent./distance;
        outlets=center+s.holderRadiusMm*direction;
        launch=center+distance.*direction;
        gap=vecnorm(launch-elevated(pool,:),2,2);
        % Only the lead outside the notch is a routing segment. Testing the
        % fictitious center-to-notch segment can reject a valid outward exit.
        clearA=wireRouteClearance(outlets,launch,ownObs);
        clearB=wireRouteClearance(launch,elevated(pool,:),globalObs);
        feasible=clearA>=radius & clearB>=radius & gap<=max(5,2*spacing);
        pool=pool(feasible); direction=direction(feasible,:); launch=launch(feasible,:);
        distance=distance(feasible); gap=gap(feasible);
        if isempty(pool), item.reason='All candidate notch launch segments hit a keepout or require an excessive jump.'; routes(k)=item; continue; end
        toExit=elevated(exitRow,:)-center; toExit=toExit-dot(toExit,sourceNormals(k,:))*sourceNormals(k,:);
        heading=zeros(numel(pool),1); if norm(toExit)>eps, heading=1-direction*unit(toExit)'; end
        cost=distance+gap+D(pool)+5*heading;
        [~,best]=min(cost); portal=pool(best); path=shortestpath(G,portal,exitRow);
        outlet=center+s.holderRadiusMm*direction(best,:);
        wire=[outlet;launch(best,:);elevated(path,:)];
        wire=wire([true;vecnorm(diff(wire),2,2)>1e-9],:);
        checked=wireRouteClearance(wire(1:end-1,:),wire(2:end,:),ownObs);
        if any(checked<radius-1e-8)
            item.reason='Final path failed independent segment-clearance verification.'; routes(k)=item; continue;
        end
        item.status='routed'; item.reason=''; item.pathVertexInd=path(:);
        item.surfacePathMm=V(path,:); item.wireCenterlineMm=wire;
        item.leadExitDirectionMm=direction(best,:); item.notchPositionMm=outlet;
        item.launchPointMm=launch(best,:); item.notchYawDeg=localYaw(direction(best,:),sourceNormals(k,:));
        item.pathLengthMm=sum(vecnorm(diff(wire),2,2)); item.minimumClearanceMm=min(checked);
        item.directToExitBlocked=wireRouteClearance(center,elevated(exitRow,:),ownObs)<radius;
        routes(k)=item;
        if s.verbose, fprintf('  wire %s: %.1f mm, notch %.1f deg\n',names{k},item.pathLengthMm,item.notchYawDeg); end
    end
    plan=struct('schema','nhpulse.wireRoutingPlan','schemaVersion',1, ...
        'passed',all(strcmp({routes.status},'routed')),'routes',routes, ...
        'exitMode',exitMode,'desiredExitPointMm',desired,'exitPointMm',V(exitRow,:), ...
        'exitWirePointMm',elevated(exitRow,:),'exitVertex',exitRow, ...
        'exitShiftMm',norm(V(exitRow,:)-desired),'options',s, ...
        'routingClearanceRadiusMm',radius,'obstacles',obs, ...
        'otherHolderCentersMm',allCenters,'otherHolderRadiiMm',allR, ...
        'eligibleVertexCount',nnz(eligible),'routingVertexCount',nnz(legal), ...
        'routingEdgeCount',nnz(use),'excludedVertexInd',excluded(:),'physicalPackingValidated',false);
end
function route=emptyRoute()
    route=struct('name','','status','unroutable','reason','','surfaceVertex',NaN, ...
        'surfacePointMm',[NaN NaN NaN],'surfaceNormalMm',[NaN NaN NaN],'siteSnapMm',NaN, ...
        'pathVertexInd',zeros(0,1),'surfacePathMm',zeros(0,3),'wireCenterlineMm',zeros(0,3), ...
        'leadExitDirectionMm',[NaN NaN NaN],'notchPositionMm',[NaN NaN NaN], ...
        'launchPointMm',[NaN NaN NaN],'notchYawDeg',NaN,'pathLengthMm',NaN, ...
        'minimumClearanceMm',NaN,'directToExitBlocked',false);
end
function obs=normalizeObstacles(value)
    obs=struct('sphereCentersMm',zeros(0,3),'sphereRadiiMm',zeros(0,1), ...
        'cylinderCentersMm',zeros(0,2),'cylinderRadiiMm',zeros(0,1),'polygonsXY',{{}});
    fields=fieldnames(obs); unknown=setdiff(fieldnames(value),fields);
    if ~isempty(unknown), error('planScalpWireRoutes:Obstacles','Unknown obstacle field: %s.',unknown{1}); end
    for j=1:numel(fields), if isfield(value,fields{j}), obs.(fields{j})=value.(fields{j}); end; end
    validateattributes(obs.sphereCentersMm,{'numeric'},{'2d','ncols',3,'finite','real'});
    validateattributes(obs.cylinderCentersMm,{'numeric'},{'2d','ncols',2,'finite','real'});
    names={'sphere','cylinder'};
    for j=1:2
        r=[names{j} 'RadiiMm']; c=[names{j} 'CentersMm']; obs.(r)=double(obs.(r)(:));
        validateattributes(obs.(r),{'numeric'},{'finite','real','nonnegative'});
        if numel(obs.(r))~=size(obs.(c),1), error('planScalpWireRoutes:Obstacles','Obstacle radii must match centers.'); end
    end
    if ~iscell(obs.polygonsXY), error('planScalpWireRoutes:Obstacles','polygonsXY must be a cell array of solid rings.'); end
    for j=1:numel(obs.polygonsXY)
        P=obs.polygonsXY{j}; validateattributes(P,{'numeric'},{'2d','ncols',2,'finite','real'});
        if size(P,1)>1 && isequal(P(1,:),P(end,:)), P=P(1:end-1,:); end
        if size(P,1)<3 || polyarea(P(:,1),P(:,2))<=eps
            error('planScalpWireRoutes:Obstacles','Keepout footprints must be nonempty, nondegenerate polygons.');
        end
        obs.polygonsXY{j}=P;
    end
end
function angle=localYaw(direction,normal)
    ref=[0 0 1]; if abs(dot(normal,ref))>0.9, ref=[1 0 0]; end
    x=unit(cross(ref,normal)); y=cross(normal,x);
    angle=atan2d(dot(direction,y),dot(direction,x));
end
function V=normalizeRows(V), V=V./max(vecnorm(V,2,2),eps); end
function v=unit(v), v=double(v(:)'); if norm(v)<=eps, error('planScalpWireRoutes:Axes','Zero direction.'); end; v=v/norm(v); end
function v=rangeLocal(v), v=max(v)-min(v); end
function tf=axisVector(x), tf=isnumeric(x)&&isreal(x)&&numel(x)==3&&all(isfinite(x(:)))&&norm(x)>eps; end
function tf=points(x), tf=isnumeric(x)&&isreal(x)&&ismatrix(x)&&size(x,2)==3&&all(isfinite(x(:))); end
function tf=scalar(x), tf=isnumeric(x)&&isreal(x)&&isscalar(x)&&isfinite(x); end
function tf=positive(x), tf=scalar(x)&&x>0; end
function tf=nonnegative(x), tf=scalar(x)&&x>=0; end
