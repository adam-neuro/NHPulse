function [targets, selected, info]=eegAnatomicalTargets(TR,K,opts)
% EEGANATOMICALTARGETS Strict paired coverage or a 10-20-inspired scalp grid.
% Called by autoElectrodeTargets. All points and landmarks must share a frame.
% Modes: surfaceSymmetric, landmark1020. Landmarks: Nas, Ini, Lpa, Rpa.
% An explicit symmetryPlanePointMm/NormalMm may replace landmarks in paired mode.
    validateattributes(K,{'numeric'},{'scalar','integer','positive','finite'});
    TR=asTriangulation(TR);
    mode=char(opts.placementMode); V=double(TR.Points);
    probe=opts; probe.placementMode='surfaceGeodesic'; probe.preferSymmetry=false;
    probe.midlineMarginMM=0; probe.vizSurfaceGeodesic=false;
    [~,~,info]=autoElectrodeTargets(TR,K,probe);
    candidates=info.candidateVertex(:);
    coverage=~info.bottomVertexMask & V(:,3)>min(V(:,3))+info.bedMarginMM;
    G=surfaceGraph(TR,coverage);
    components=conncomp(G); groups=components(candidates);
    counts=accumarray(groups(:),1); [~,component]=max(counts);
    candidates=candidates(groups==component); coverage=coverage & components(:)==component;
    if numel(candidates)<K
        error('eegAnatomicalTargets:Disconnected','The largest usable scalp component has fewer than %d legal sites.',K);
    end
    [origin,lr,ap,up,landmarks]=anatomicalAxes(opts);
    residualLimit=option(opts,'maxMirrorSnapMM',1.5);
    midlineTolerance=option(opts,'midlineToleranceMm',1.5);
    validateattributes(residualLimit,{'numeric'},{'scalar','positive','finite'});
    validateattributes(midlineTolerance,{'numeric'},{'scalar','positive','finite'});
    if strcmpi(mode,'surfaceSymmetric')
        [selected,pairs]=pairedCoverage(V,TR.ConnectivityList,G,coverage,candidates, ...
            K,origin,lr,opts,residualLimit,midlineTolerance);
        labels=arrayfun(@(i) sprintf('EEG%d',i),(1:K)','UniformOutput',false);
        ideal=[]; displacement=[];
    else
        if isempty(landmarks)
            error('eegAnatomicalTargets:MissingLandmarks','landmark1020 needs Nas, Ini, Lpa and Rpa in the scalp frame.');
        end
        reference=asTriangulation(option(opts,'eegReferenceSurface',TR));
        [ideal,labels]=landmarkGrid(reference,landmarks,origin,lr,ap,up,K,opts);
        selected=zeros(K,1); displacement=zeros(K,1);
        for j=1:K
            pool=setdiff(candidates,selected(1:j-1),'stable');
            if endsWith(labels{j},'z')
                pool=pool(abs((V(pool,:)-origin)*lr')<=midlineTolerance);
            end
            if isempty(pool), error('eegAnatomicalTargets:NoLegalSite','No legal site for %s.',labels{j}); end
            [displacement(j),row]=min(vecnorm(V(pool,:)-ideal(j,:),2,2)); selected(j)=pool(row);
        end
        limit=option(opts,'maxLandmarkDisplacementMm',10);
        validateattributes(limit,{'numeric'},{'scalar','nonnegative','finite'});
        bad=displacement>limit;
        if any(bad)
            error('eegAnatomicalTargets:LandmarkDisplacement', ...
                'Excluded/cropped sites %s require more than %g mm movement. Change sites/exclusions or the explicit displacement limit.', ...
                strjoin(labels(bad),', '),limit);
        end
        pairs=zeros(0,2);
        if any(displacement>option(opts,'landmarkWarnDistanceMm',3))
            warning('eegAnatomicalTargets:AdjustedLandmarks', ...
                '10-20-inspired sites moved up to %.2f mm to legal vertices; inspect saved displacement diagnostics.',max(displacement));
        end
    end
    targets=V(selected,:);
    info.P2D=targets(:,1:2);
    info.preferSymmetry=strcmpi(mode,'surfaceSymmetric');
    info.distMidlineMM=abs((V-origin)*lr');
    info.placementMode=mode; info.siteLabels=labels;
    info.symmetryChannelPairs=pairs; info.symmetryPairs=selected(pairs);
    info.symmetryPlanePointMm=origin; info.symmetryPlaneNormalMm=lr;
    info.anatomicalAnteriorAxisMm=ap; info.anatomicalSuperiorAxisMm=up;
    info.landmarkIdealCoordinatesMm=ideal; info.landmarkDisplacementMm=displacement;
    info.candidateVertex=candidates; info.eligibleMask=false(size(V,1),1);
    info.eligibleMask(candidates)=true;
    info.mirrorSnapMM=zeros(size(pairs,1),1);
    info.pairMidlineDistanceMM=zeros(size(pairs,1),1);
    info.pairEuclideanDistanceMM=zeros(size(pairs,1),1);
    for j=1:size(pairs,1)
        reflected=reflect(V(selected(pairs(j,1)),:),origin,lr);
        info.mirrorSnapMM(j)=norm(reflected-V(selected(pairs(j,2)),:));
        pointPair=V(selected(pairs(j,:)),:);
        info.pairMidlineDistanceMM(j)=sum(abs((pointPair-origin)*lr'));
        info.pairEuclideanDistanceMM(j)=norm(diff(pointPair));
    end
    D=distances(G,selected,selected); D(1:K+1:end)=inf;
    info.nearestNeighborGeodesicMM=min(D,[],2);
    info.coverageMask=coverage;
    info.isHuman1020Standard=false;
end

function [origin,lr,ap,up,L]=anatomicalAxes(opts)
    L=option(opts,'anatomicalLandmarksMm',[]);
    if ~isempty(L)
        names={'Nas','Ini','Lpa','Rpa'};
        for i=1:numel(names)
            if ~isfield(L,names{i}) || ~isequal(size(L.(names{i})),[1 3]) || any(~isfinite(L.(names{i})))
                error('eegAnatomicalTargets:BadLandmarks','Missing/invalid landmark %s.',names{i});
            end
        end
        origin=0.5*(L.Lpa+L.Rpa); ap=unit(L.Nas-L.Ini);
        lr=L.Rpa-L.Lpa; lr=unit(lr-dot(lr,ap)*ap);
        % Full-head centroids may lie below the ears; preserve anatomical handedness.
        up=unit(cross(lr,ap));
    elseif isfield(opts,'symmetryPlanePointMm') && isfield(opts,'symmetryPlaneNormalMm')
        origin=double(opts.symmetryPlanePointMm); lr=unit(double(opts.symmetryPlaneNormalMm));
        validateattributes(origin,{'numeric'},{'size',[1 3],'finite','real'});
        candidate=[0 1 0]; if abs(dot(candidate,lr))>0.9, candidate=[0 0 1]; end
        ap=unit(candidate-dot(candidate,lr)*lr); up=unit(cross(lr,ap));
    else
        error('eegAnatomicalTargets:MissingLandmarks', ...
            'Choose Nas, Ini, Lpa and Rpa, or explicitly supply a symmetry plane. Printer X is not assumed anatomical.');
    end
end
function out=unit(v)
    validateattributes(v,{'numeric'},{'size',[1 3],'real','finite'});
    if norm(v)<1e-8, error('eegAnatomicalTargets:DegenerateLandmarks','Landmarks do not define independent anatomical axes.'); end
    out=v/norm(v);
end
function out=reflect(V,origin,normal), out=V-2*((V-origin)*normal')*normal; end

function [selected,pairRows]=pairedCoverage(V,F,G,coverage,candidates,K,o,n,opts,tolerance,midTolerance)
    signed=(V-o)*n'; lateralMargin=max(midTolerance,option(opts,'midlineMarginMM',0));
    right=candidates(signed(candidates)>lateralMargin);
    left=candidates(signed(candidates)<-lateralMargin);
    mids=option(opts,'eegMidlineCount',mod(K,2));
    validateattributes(mids,{'numeric'},{'scalar','integer','nonnegative','<=',K});
    if mod(K-mids,2), error('eegAnatomicalTargets:MidlineParity','The non-midline contact count must be even.'); end
    pairs=zeros(0,2);
    for start=1:128:numel(right)
        block=right(start:min(start+127,numel(right)));
        if isempty(left), break; end
        [d,row]=min(pdist2(reflect(V(block,:),o,n),V(left,:)),[],2);
        keep=d<=tolerance; pairs=[pairs;block(keep),left(row(keep))]; %#ok<AGROW>
    end
    selected=zeros(0,1);
    midCandidates=candidates(abs(signed(candidates))<=midTolerance);
    for j=1:mids
        available=setdiff(midCandidates,selected);
        if isempty(available), error('eegAnatomicalTargets:NoMidline','No distinct legal midline contact remains.'); end
        if isempty(selected), score=-vecnorm(V(available,:)-mean(V(candidates,:),1),2,2);
        else, score=min(distances(G,selected,available),[],1)'; end
        [~,best]=max(score); selected(end+1,1)=available(best); %#ok<AGROW>
    end
    pairRows=zeros((K-mids)/2,2);
    for j=1:size(pairRows,1)
        available=~ismember(pairs(:,1),selected)&~ismember(pairs(:,2),selected);
        if ~any(available)
            error('eegAnatomicalTargets:SymmetryInfeasible', ...
                'Cannot place %d legal paired contacts within %.2f mm mirror tolerance. No asymmetric fallback was used.',K,tolerance);
        end
        pool=pairs(available,:);
        if isempty(selected)
            score=-vecnorm(0.5*(V(pool(:,1),:)+V(pool(:,2),:))-mean(V(candidates,:),1),2,2);
        else
            d=min(distanceRows(G,selected,pool(:)),[],1)'; d=reshape(d,size(pool));
            score=min(d,[],2);
        end
        [~,best]=max(score); chosen=pool(best,:);
        pairRows(j,:)=numel(selected)+(1:2); selected=[selected;chosen(:)]; %#ok<AGROW>
    end
    coverageRows=find(coverage); weights=vertexAreas(V,F); weights=weights(coverageRows);
    iterations=option(opts,'eegRefineIterations',5);
    validateattributes(iterations,{'numeric'},{'scalar','integer','nonnegative','<=',100});
    for iter=1:iterations
        previous=selected;
        d=distances(G,selected,coverageRows); [~,owner]=min(d,[],1);
        centroids=V(selected,:); area=zeros(K,1);
        for j=1:K
            rows=owner(:)==j; w=weights(rows); area(j)=sum(w);
            if area(j)>0, centroids(j,:)=sum(V(coverageRows(rows),:).*w,1)/area(j); end
        end
        spacing=sqrt(max(sum(area)/K,eps));
        for j=1:size(pairRows,1)
            slots=pairRows(j,:); others=selected; others(slots)=[];
            available=~ismember(pairs(:,1),others)&~ismember(pairs(:,2),others);
            pool=pairs(available,:);
            score=sum((V(pool(:,1),:)-centroids(slots(1),:)).^2,2)+ ...
                sum((V(pool(:,2),:)-centroids(slots(2),:)).^2,2);
            [~,order]=sort(score); order=order(1:min(80,numel(order))); pool=pool(order,:); score=score(order);
            if ~isempty(others)
                nearest=min(distanceRows(G,others,pool(:)),[],1)'; nearest=reshape(nearest,size(pool));
                score=score+4*sum(max(0,0.75*spacing-nearest).^2,2);
            end
            separation=diag(distanceRows(G,pool(:,1),pool(:,2)));
            score=score+8*max(0,0.75*spacing-separation).^2;
            [~,best]=min(score); selected(slots)=pool(best,:)';
        end
        if isequal(selected,previous), break; end
    end
end

function [points,labels]=landmarkGrid(TR,L,o,lr,ap,up,K,opts)
    [fractions,labels]=template(K,opts);
    V=double(TR.Points); edge=edges(TR); typical=median(vecnorm(V(edge(:,1),:)-V(edge(:,2),:),2,2));
    width=max((V-o)*lr')-min((V-o)*lr'); band=max(2.5*typical,0.025*width);
    superior=(V-o)*up'; upper=superior>=-band;
    sagittal=upper & abs((V-o)*lr')<=band;
    centerRows=find(sagittal);
    if isempty(centerRows), error('eegAnatomicalTargets:ReferencePath','No midsagittal reference surface remains; inspect landmarks/frame.'); end
    [~,row]=max(superior(centerRows)); crown=centerRows(row);
    centerTR=surfaceGraph(TR,sagittal);
    nas=nearest(V,L.Nas,centerRows); ini=nearest(V,L.Ini,centerRows);
    first=shortestpath(centerTR,nas,crown); last=shortestpath(centerTR,crown,ini);
    requirePath(first); requirePath(last);
    centerPath=[first,last(2:end)]; requirePath(centerPath);
    points=zeros(K,3);
    for u=unique(fractions(:,1))'
        center=pointAlong(V(centerPath,:),u);
        rowMask=upper & abs((V-center)*ap')<=band;
        rows=find(rowMask);
        if isempty(rows), error('eegAnatomicalTargets:ReferencePath','No transverse reference surface remains.'); end
        G=surfaceGraph(TR,rowMask);
        signed=(V(rows,:)-o)*lr'; [~,left]=min(signed); [~,right]=max(signed);
        middle=nearest(V,center,rows);
        first=shortestpath(G,rows(left),middle); last=shortestpath(G,middle,rows(right));
        requirePath(first); requirePath(last);
        path=[first,last(2:end)]; requirePath(path);
        which=find(fractions(:,1)==u);
        for j=which', points(j,:)=pointAlong(V(path,:),fractions(j,2)); end
    end
end
function [fractions,labels]=template(K,opts)
    pairs={'C3','C4';'P3','P4';'F3','F4';'O1','O2';'Fp1','Fp2';'T7','T8';'P7','P8';'F7','F8'};
    pairFractions=[.5 .3 .7;.7 .3 .7;.3 .3 .7;.9 .35 .65;.1 .35 .65;.5 .1 .9;.7 .1 .9;.3 .1 .9];
    allLabels={'Cz';'Fz';'Pz'}; allFractions=[.5 .5;.3 .5;.7 .5];
    for j=1:8
        allLabels=[allLabels;pairs(j,:)']; %#ok<AGROW>
        allFractions=[allFractions;pairFractions(j,[1 2]);pairFractions(j,[1 3])]; %#ok<AGROW>
    end
    labels=option(opts,'eeg1020Labels',{});
    if isempty(labels)
        if K>19, error('eegAnatomicalTargets:ChannelCount','The 10-20-inspired template supports 1 to 19 sites, or choose uniform/symmetric coverage.'); end
        mids=max(mod(K,2),K-16);
        labels=allLabels([1:mids,4:(3+K-mids)]);
    else
        labels=cellstr(labels(:));
        if numel(labels)~=K || numel(unique(lower(string(labels))))~=K
            error('eegAnatomicalTargets:Labels','eeg1020Labels must contain %d unique template labels.',K);
        end
    end
    [found,rows]=ismember(lower(string(labels)),lower(string(allLabels)));
    if ~all(found), error('eegAnatomicalTargets:Labels','Unsupported 10-20-inspired label.'); end
    labels=labels(:); fractions=allFractions(rows,:);
end
function p=pointAlong(V,fraction)
    d=[0;cumsum(vecnorm(diff(V),2,2))]; [d,rows]=unique(d,'stable');
    if numel(d)<2, error('eegAnatomicalTargets:ReferencePath','Reference arc has zero length.'); end
    p=interp1(d,V(rows,:),fraction*d(end));
end
function requirePath(path)
    if numel(path)<2, error('eegAnatomicalTargets:ReferencePath','Reference scalp arcs are disconnected. Use a complete outer scalp and inspect fiducials.'); end
end
function row=nearest(V,p,rows), [~,index]=min(vecnorm(V(rows,:)-p,2,2)); row=rows(index); end
function G=surfaceGraph(TR,keep)
    E=edges(TR); V=double(TR.Points); E=E(keep(E(:,1))&keep(E(:,2)),:);
    G=graph(E(:,1),E(:,2),vecnorm(V(E(:,1),:)-V(E(:,2),:),2,2),size(V,1));
end
function D=distanceRows(G,from,to)
    [source,~,sourceRows]=unique(from(:)); [target,~,targetRows]=unique(to(:));
    D=distances(G,source,target); D=D(sourceRows,targetRows);
end
function areas=vertexAreas(V,F)
    a=vecnorm(cross(V(F(:,2),:)-V(F(:,1),:),V(F(:,3),:)-V(F(:,1),:),2),2,2)/6;
    areas=accumarray(F(:),repmat(a,3,1),[size(V,1),1]);
end
function value=option(opts,key,default)
    value=default; if isfield(opts,key)&&~isempty(opts.(key)), value=opts.(key); end
end
function TR=asTriangulation(TR)
    if isa(TR,'triangulation'), return; end
    if isstruct(TR)&&all(isfield(TR,{'Points','ConnectivityList'}))
        TR=triangulation(double(TR.ConnectivityList),double(TR.Points));
    elseif isstruct(TR)&&all(isfield(TR,{'vertices','faces'}))
        TR=triangulation(double(TR.faces),double(TR.vertices));
    else
        error('eegAnatomicalTargets:BadSurface','Provide a triangulation or a Points/ConnectivityList mesh.');
    end
end
