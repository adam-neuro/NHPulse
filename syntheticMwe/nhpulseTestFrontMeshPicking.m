function report=nhpulseTestFrontMeshPicking()
% Front/back hits must not depend on vertex proximity, ordering, or winding.
    vertices=[-2 -2 1;2 -2 1;0 2 1;-2 -2 -1;2 -2 -1;0 2 -1];
    faces=[4 5 6;1 2 3];
    [point,face,distance]=acsMeshRayIntersection(faces,vertices,[0 0 5],[0 0 -2]);
    assert(isequal(point,[0 0 1])&&face==2&&abs(distance-4)<1e-12);
    [point,face]=acsMeshRayIntersection(fliplr(faces),vertices,[0 0 -5],[0 0 1]);
    assert(isequal(point,[0 0 -1])&&face==1);
    [~,face]=acsMeshRayIntersection(faces,vertices,[0 0 0],[0 0 1]); assert(face==2);
    [point,face,distance]=acsMeshRayIntersection(faces,vertices,[10 0 5],[0 0 -1]);
    assert(isempty(face)&&all(isnan(point))&&isinf(distance));
    [~,face]=acsMeshRayIntersection(faces,vertices,[0 0 5],[0 0 1]); assert(isempty(face));
    [~,face]=acsMeshRayIntersection(faces,vertices,[0 0 5],[1 0 0]); assert(isempty(face));
    report=struct('passed',true); disp('Camera-facing mesh ray picking self-test: PASS');
end
