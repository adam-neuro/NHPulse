function clearance=wireRouteClearance(A,B,obstacles)
% WIREROUTECLEARANCE Exact segment clearance from spheres and vertical keepouts.
% A/B: N-by-3 endpoints, same millimeter frame. Negative means inside sphere
% or cylinder; zero means polygon intersection/contact. Polygons are solid
% XY footprints extruded through Z, so routes cannot pass over an implant.
    validateattributes(A,{'numeric'},{'2d','ncols',3,'finite','real'});
    validateattributes(B,{'numeric'},{'size',size(A),'finite','real'});
    clearance=inf(size(A,1),1);
    if isempty(A), return; end
    if isfield(obstacles,'sphereCentersMm')
        C=obstacles.sphereCentersMm; R=obstacles.sphereRadiiMm;
        for j=1:size(C,1), clearance=min(clearance,pointSegmentDistance(C(j,:),A,B)-R(j)); end
    end
    if isfield(obstacles,'cylinderCentersMm')
        C=obstacles.cylinderCentersMm; R=obstacles.cylinderRadiiMm;
        for j=1:size(C,1), clearance=min(clearance,pointSegmentDistance(C(j,:),A(:,1:2),B(:,1:2))-R(j)); end
    end
    if isfield(obstacles,'polygonsXY')
        for j=1:numel(obstacles.polygonsXY)
            P=obstacles.polygonsXY{j};
            inside=inpolygon(A(:,1),A(:,2),P(:,1),P(:,2)) | ...
                inpolygon(B(:,1),B(:,2),P(:,1),P(:,2));
            d=inf(size(A,1),1);
            for k=1:size(P,1)
                C=P(k,:); D=P(mod(k,size(P,1))+1,:);
                v=B(:,1:2)-A(:,1:2); w=D-C;
                c=cross2(v,C-A(:,1:2)); e=cross2(v,D-A(:,1:2));
                f=cross2(w,A(:,1:2)-C); g=cross2(w,B(:,1:2)-C);
                overlap=all(max(min(A(:,1:2),B(:,1:2)),min(C,D))<= ...
                    min(max(A(:,1:2),B(:,1:2)),max(C,D))+1e-10,2);
                intersects=overlap & c.*e<=0 & f.*g<=0;
                edgeDistance=min([pointSegmentDistance(A(:,1:2),C,D), ...
                    pointSegmentDistance(B(:,1:2),C,D), ...
                    pointSegmentDistance(C,A(:,1:2),B(:,1:2)), ...
                    pointSegmentDistance(D,A(:,1:2),B(:,1:2))],[],2);
                edgeDistance(intersects)=0; d=min(d,edgeDistance);
            end
            d(inside)=0; clearance=min(clearance,d);
        end
    end
end
function d=pointSegmentDistance(P,A,B)
    delta=B-A; denom=sum(delta.^2,2); denom=max(denom,eps);
    t=sum((P-A).*delta,2)./denom; t=max(0,min(1,t));
    d=vecnorm(P-(A+t.*delta),2,2);
end
function c=cross2(A,B), c=A(:,1).*B(:,2)-A(:,2).*B(:,1); end
