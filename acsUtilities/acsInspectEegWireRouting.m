function fig=acsInspectEegWireRouting(plan,varargin)
% ACSINSPECTEEGWIREROUTING Inspect a saved routing plan, without recomputing it.
    p=inputParser; addParameter(p,'visible','on',@(x) any(strcmp(x,{'on','off'}))); parse(p,varargin{:});
    if ischar(plan)||isstring(plan), S=acsLoadDataReport(char(plan),'data'); plan=S.data; end
    if ~isfield(plan,'schema')||~strcmp(plan.schema,'nhpulse.wireRoutingPlan')
        error('acsInspectEegWireRouting:Plan','Expected an EEG wire-routing plan.');
    end
    TR=triangulation(plan.surfaceMesh.ConnectivityList,plan.surfaceMesh.Points);
    fig=acsQcFigure('Name','EEG wire routing and notch directions','Visible',p.Results.visible, ...
        'Color','w','Position',acsFigurePosition([1000 760]));
    ax=axes(fig); hold(ax,'on');
    trisurf(TR,'Parent',ax,'FaceColor',[0.7 0.75 0.78],'EdgeColor','none','FaceAlpha',0.25);
    colors=lines(numel(plan.routes));
    for k=1:numel(plan.routes)
        r=plan.routes(k); point=r.surfacePointMm;
        scatter3(ax,point(1),point(2),point(3),45,colors(k,:),'filled');
        text(ax,point(1),point(2),point(3),[' ' r.name],'Interpreter','none');
        if strcmp(r.status,'routed')
            W=r.wireCenterlineMm; plot3(ax,W(:,1),W(:,2),W(:,3),'-','Color',colors(k,:),'LineWidth',2);
            d=r.leadExitDirectionMm*5;
            quiver3(ax,r.notchPositionMm(1),r.notchPositionMm(2),r.notchPositionMm(3),d(1),d(2),d(3),0,'Color',colors(k,:),'LineWidth',2);
        else
            scatter3(ax,point(1),point(2),point(3),110,[0.85 0.1 0.15],'x','LineWidth',2);
        end
    end
    polygons=plan.obstacles.polygonsXY;
    if isfield(plan,'excludedVertexInd') && ~isempty(plan.excludedVertexInd)
        P=TR.Points(plan.excludedVertexInd,:);
        scatter3(ax,P(:,1),P(:,2),P(:,3),14,[0.85 0.2 0.2],'x');
    end
    for k=1:numel(polygons)
        prism(ax,polygons{k},[min(TR.Points(:,3)),max(TR.Points(:,3))+2]);
    end
    for k=1:size(plan.obstacles.cylinderCentersMm,1)
        theta=linspace(0,2*pi,49)'; C=plan.obstacles.cylinderCentersMm(k,:);
        P=C+plan.obstacles.cylinderRadiiMm(k)*[cos(theta),sin(theta)];
        prism(ax,P,[min(TR.Points(:,3)),max(TR.Points(:,3))+2]);
    end
    for k=1:size(plan.obstacles.sphereCentersMm,1)
        radius=plan.obstacles.sphereRadiiMm(k); if radius<=0, continue; end
        [x,y,z]=sphere(18); C=plan.obstacles.sphereCentersMm(k,:);
        surf(ax,C(1)+radius*x,C(2)+radius*y,C(3)+radius*z,'FaceColor',[0.85 0.2 0.2],'FaceAlpha',0.12,'EdgeColor','none');
    end
    P=plan.exitWirePointMm; scatter3(ax,P(1),P(2),P(3),160,[0.1 0.1 0.1],'p','filled');
    text(ax,P(1),P(2),P(3),' Bundle exit','FontWeight','bold');
    axis(ax,'equal'); axis(ax,'vis3d'); grid(ax,'on'); view(ax,35,35);
    xlabel(ax,'Print X (mm)'); ylabel(ax,'Print Y (mm)'); zlabel(ax,'Print Z (mm)');
    title(ax,sprintf('EEG leads: %d/%d routed; clearance radius %.2f mm', ...
        nnz(strcmp({plan.routes.status},'routed')),numel(plan.routes),plan.routingClearanceRadiusMm));
    camlight(ax,'headlight'); lighting(ax,'gouraud');
end
function prism(ax,P,limits)
    P=[P;P(1,:)];
    surf(ax,[P(:,1),P(:,1)],[P(:,2),P(:,2)],repmat(limits,size(P,1),1), ...
        'FaceColor',[0.85 0.2 0.2],'FaceAlpha',0.1,'EdgeColor','none');
    plot3(ax,P(:,1),P(:,2),limits(2)*ones(size(P,1),1),'Color',[0.7 0.05 0.05]);
end
