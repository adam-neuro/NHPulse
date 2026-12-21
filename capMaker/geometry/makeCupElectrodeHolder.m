function [TR, info] = makeCupElectrodeHolder(varargin)
% MAKECUPELECTRODEHOLDER Parametric split-ring EEG cup seat, in millimeters.
% A prototype, not a verified Natus mechanical specification. The cup faces
% the open z=0 side; a full-height +X notch admits its lead. Print in TPE.
% cupDiameterMm defaults to 6. Cup depth/fit must be checked on real hardware.
    p=inputParser;
    addParameter(p,'cupDiameterMm',6,@positive);
    addParameter(p,'cupDepthMm',2,@positive);
    addParameter(p,'radialClearanceMm',0.15,@nonnegative);
    addParameter(p,'wallThicknessMm',1.4,@positive);
    addParameter(p,'retentionOverlapMm',0.25,@positive);
    addParameter(p,'backOverlapMm',0.65,@positive);
    addParameter(p,'lipHeightMm',0.5,@positive);
    addParameter(p,'wireSlotWidthMm',1.8,@positive);
    addParameter(p,'angularSegments',96,@(x) positive(x)&&x==round(x)&&x>=16&&x<=2000);
    parse(p,varargin{:}); s=p.Results;
    r=s.cupDiameterMm/2; cavity=r+s.radialClearanceMm;
    throat=r-s.retentionOverlapMm; back=r-s.backOverlapMm;
    if min(throat,back)<=0 || s.cupDepthMm<=s.lipHeightMm || ...
            s.wireSlotWidthMm>=2*min(throat,back)
        error('makeCupElectrodeHolder:InvalidFit', ...
            'Overlaps/notch must leave a positive opening; cupDepthMm must exceed lipHeightMm.');
    end
    outside=cavity+s.wallThicknessMm; height=s.cupDepthMm+s.lipHeightMm;
    profile=[throat 0; outside 0; outside height; back height; ...
        back s.cupDepthMm; cavity s.cupDepthMm; ...
        cavity s.lipHeightMm; throat s.lipHeightMm];
    gap=asin(s.wireSlotWidthMm/(2*min(throat,back)));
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
    TR=triangulation(F,V);
    info=struct('schema','nhpulse.cupHolder','schemaVersion',1, ...
        'options',s,'cupFacePlaneZMm',0,'leadExitDirection',[1 0 0], ...
        'cavityDiameterMm',2*cavity,'scalpOpeningDiameterMm',2*throat, ...
        'backOpeningDiameterMm',2*back,'outsideDiameterMm',2*outside, ...
        'heightMm',height,'fitValidated',false);
end
function tf=positive(x), tf=isnumeric(x)&&isreal(x)&&isscalar(x)&&isfinite(x)&&x>0; end
function tf=nonnegative(x), tf=isnumeric(x)&&isreal(x)&&isscalar(x)&&isfinite(x)&&x>=0; end
