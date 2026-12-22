function report=nhpulseTestWireRoutingGraphics(varargin)
% Curved-scalp routing, saved QC, and hidden/deferred replay without a GUI.
    p=inputParser; addParameter(p,'outputDir','',@(x) ischar(x)||isstring(x)); parse(p,varargin{:});
    root=char(p.Results.outputDir); disposable=isempty(root);
    if disposable, root=tempname; end
    if ~isfolder(root), mkdir(root); end
    before=findall(groot,'Type','figure'); cleaner=onCleanup(@() cleanup(root,disposable,before));
    [x,y]=meshgrid(-40:2:40,-35:2:35); z=30-0.005*(x.^2+y.^2);
    V=[x(:),y(:),z(:)]; TRskin=triangulation(delaunay(x(:),y(:)),V);
    meta=struct('align',struct('R',eye(3)),'print',struct('T_world2print',eye(4)));
    cache=fullfile(root,'skin.mat'); save(cache,'TRskin','meta');
    sites=[-24 19;24 19]; sites(:,3)=30-0.005*sum(sites.^2,2);
    layout=struct('names',{{'EEG1';'EEG2'}},'layoutCoordinatesMm',sites, ...
        'skinSource',struct('cacheFile',cache),'implantExclusions', ...
        struct('coordinateFrame','capMakerPrintMm','keepoutPoly',polyshape([-7 7 7 -7],[-3 -3 8 8])));
    settings=struct('holderRadiusMm',3,'holderHeightMm',2,'bundleDiameterMm',2);
    deferred=nhpulseDeferQcFigures(); %#ok<NASGU> Lifetime guard for hidden QC creation.
    out=acsPlanEegWireRouting(layout,'routingOptions',settings,'outputFile',fullfile(root,'eeg_wire_routing.mat'), ...
        'showFigures',true,'saveFigures',true,'verbose',false,'force',true);
    assert(out.passed&&strcmp(out.figure.Visible,'off')&&isfile(out.qcFile));
    pixels=imread(out.qcFile); assert(std(double(pixels(:)))>5);
    close(out.figure); clear deferred;
    fig=acsInspectEegWireRouting(out.outputFile,'visible','off');
    assert(isscalar(findall(fig,'Type','axes')));
    assert(numel(findall(fig,'Type','quiver'))==numel(out.routes));
    S=load(out.outputFile); assert(~isfield(S.data,'figure'));
    report=struct('passed',true);
end
function cleanup(root,disposable,before)
    close(setdiff(findall(groot,'Type','figure'),before));
    if disposable
        folder=char(java.io.File(root).getCanonicalPath());
        temp=char(java.io.File(tempdir).getCanonicalPath());
        if isfolder(folder)&&startsWith(lower(folder),[lower(temp) filesep]), rmdir(folder,'s'); end
    end
end
