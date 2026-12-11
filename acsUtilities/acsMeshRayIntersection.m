function [point,faceIndex,distance]=acsMeshRayIntersection(faces,vertices,origin,direction)
% ACSMESHRAYINTERSECTION First forward triangle hit, independent of winding.
% Returns [NaN NaN NaN], [], Inf if the ray misses.
    validateattributes(origin,{'numeric'},{'vector','numel',3,'finite'});
    validateattributes(direction,{'numeric'},{'vector','numel',3,'finite'});
    origin=double(origin(:).'); direction=double(direction(:).');
    if norm(direction)==0, error('acsMeshRayIntersection:BadDirection','Ray direction must be nonzero.'); end
    direction=direction/norm(direction);
    point=[NaN NaN NaN]; faceIndex=[]; distance=Inf;
    if isempty(faces), return; end
    a=double(vertices(faces(:,1),:));
    e1=double(vertices(faces(:,2),:))-a; e2=double(vertices(faces(:,3),:))-a;
    rays=repmat(direction,size(faces,1),1);
    p=cross(rays,e2,2); determinant=sum(e1.*p,2);
    threshold=64*eps*sqrt(sum(e1.^2,2).*sum(e2.^2,2));
    valid=abs(determinant)>threshold;
    inverse=zeros(size(determinant)); inverse(valid)=1./determinant(valid);
    delta=bsxfun(@minus,origin,a);
    u=sum(delta.*p,2).*inverse;
    q=cross(delta,e1,2); v=sum(rays.*q,2).*inverse;
    t=sum(e2.*q,2).*inverse;
    tolerance=1e-9;
    valid=valid&isfinite(t)&u>=-tolerance&v>=-tolerance&u+v<=1+tolerance&t>=0;
    t(~valid)=Inf; [distance,index]=min(t);
    if isfinite(distance), faceIndex=index; point=origin+distance*direction; end
end
