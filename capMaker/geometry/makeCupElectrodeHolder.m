function [TR, info] = makeCupElectrodeHolder(varargin)
% MAKECUPELECTRODEHOLDER Parametric split-ring EEG cup seat, in millimeters.
% A prototype, not a verified Natus mechanical specification. The cup faces
% the open z=0 side; a full-height notch defaults to +X. Print in TPE.
% cupDiameterMm defaults to 6. Cup depth/fit must be checked on real hardware.
% Explicit aperture diameters override overlaps. Back deck thickness is
% independent of the scalp lip. wireExitAngleDeg rotates the notch locally.
    p=inputParser;
    addParameter(p,'cupDiameterMm',6,@positive);
    addParameter(p,'cupDepthMm',2,@positive);
    addParameter(p,'radialClearanceMm',0.15,@nonnegative);
    addParameter(p,'wallThicknessMm',1.4,@positive);
    addParameter(p,'retentionOverlapMm',0.25,@positive);
    addParameter(p,'backOverlapMm',0.65,@positive);
    addParameter(p,'lipHeightMm',0.5,@positive);
    addParameter(p,'scalpOpeningDiameterMm',[],@optionalPositive);
    addParameter(p,'backOpeningDiameterMm',[],@optionalPositive);
    addParameter(p,'backDeckThicknessMm',[],@optionalPositive);
    addParameter(p,'wireSlotWidthMm',1.8,@positive);
    addParameter(p,'wireSlotReferenceDiameterMm',[],@optionalPositive);
    addParameter(p,'wireExitAngleDeg',0,@finiteScalar);
    addParameter(p,'angularSegments',96,@(x) positive(x)&&x==round(x)&&x>=16&&x<=2000);
    parse(p,varargin{:}); s=p.Results;
    r=s.cupDiameterMm/2; cavity=r+s.radialClearanceMm;
    throat=r-s.retentionOverlapMm; back=r-s.backOverlapMm;
    if ~isempty(s.scalpOpeningDiameterMm), throat=s.scalpOpeningDiameterMm/2; end
    if ~isempty(s.backOpeningDiameterMm), back=s.backOpeningDiameterMm/2; end
    if isempty(s.backDeckThicknessMm), s.backDeckThicknessMm=s.lipHeightMm; end
    if isempty(s.wireSlotReferenceDiameterMm), s.wireSlotReferenceDiameterMm=2*min(throat,back); end
    if min(throat,back)<=0 || s.cupDepthMm<=s.lipHeightMm || ...
            max(throat,back)>=r || s.wireSlotWidthMm>=s.wireSlotReferenceDiameterMm
        error('makeCupElectrodeHolder:InvalidFit', ...
            'Apertures must be positive and smaller than the cup. Slot width must be below its reference diameter; depth must exceed scalp lip height.');
    end
    s.scalpOpeningDiameterMm=2*throat; s.backOpeningDiameterMm=2*back;
    s.retentionOverlapMm=r-throat; s.backOverlapMm=r-back;
    s.wireExitAngleDeg=mod(s.wireExitAngleDeg,360);
    outside=cavity+s.wallThicknessMm; height=s.cupDepthMm+s.backDeckThicknessMm;
    profile=[throat 0; outside 0; outside height; back height; ...
        back s.cupDepthMm; cavity s.cupDepthMm; ...
        cavity s.lipHeightMm; throat s.lipHeightMm];
    gap=asin(s.wireSlotWidthMm/s.wireSlotReferenceDiameterMm);
    theta=linspace(gap,2*pi-gap,s.angularSegments+1);
    n=size(profile,1); V=zeros(n*numel(theta),3);
    for k=1:numel(theta)
        rows=(k-1)*n+(1:n);
        V(rows,:)=[profile(:,1)*cos(theta(k)),profile(:,1)*sin(theta(k)),profile(:,2)];
    end
    F=zeros(2*n*s.angularSegments,3); row=0;
    for k=1:s.angularSegments
        for j=1:n
            next=mod(j,n)+1; a=(k-1)*n+j; b=k*n+j;
            c=k*n+next; d=(k-1)*n+next;
            F(row+(1:2),:)=[a b c;a c d]; row=row+2;
        end
    end
    cap=triangulation(polyshape(profile(:,1),profile(:,2),'Simplify',false));
    [found,map]=ismember(cap.Points,profile,'rows');
    assert(all(found),'Unexpected new profile vertices during triangulation.');
    ends=map(cap.ConnectivityList);
    F=[F; ends; ends(:,[1 3 2])+n*s.angularSegments];
    volume=sum(dot(V(F(:,1),:),cross(V(F(:,2),:),V(F(:,3),:),2),2))/6;
    if volume<0, F=F(:,[1 3 2]); end
    angle=s.wireExitAngleDeg;
    rotation=[cosd(angle) -sind(angle) 0;sind(angle) cosd(angle) 0;0 0 1];
    V=V*rotation';
    TR=triangulation(F,V);
    info=struct('schema','nhpulse.cupHolder','schemaVersion',2, ...
        'options',s,'cupFacePlaneZMm',0,'leadExitDirection',[cosd(angle) sind(angle) 0], ...
        'cavityDiameterMm',2*cavity,'scalpOpeningDiameterMm',2*throat, ...
        'backOpeningDiameterMm',2*back,'outsideDiameterMm',2*outside, ...
        'cupCavityZRangeMm',[s.lipHeightMm s.cupDepthMm], ...
        'backDeckThicknessMm',s.backDeckThicknessMm, ...
        'wireSlotAngularWidthDeg',2*asind(s.wireSlotWidthMm/s.wireSlotReferenceDiameterMm), ...
        'wireSlotWidthAtCavityMm',2*cavity*sin(gap), ...
        'heightMm',height,'fitValidated',false);
end
function tf=positive(x), tf=isnumeric(x)&&isreal(x)&&isscalar(x)&&isfinite(x)&&x>0; end
function tf=nonnegative(x), tf=isnumeric(x)&&isreal(x)&&isscalar(x)&&isfinite(x)&&x>=0; end
function tf=optionalPositive(x), tf=isempty(x)||positive(x); end
function tf=finiteScalar(x), tf=isnumeric(x)&&isreal(x)&&isscalar(x)&&isfinite(x); end
