function out=acsPlanEegWireRouting(layoutOrReport,varargin)
% ACSPLANEEGWIREROUTING Default EEG lead routing; no selection GUI.
% Accept a final layout or manufacturing/preflight MAT report/struct. Use the
% complete printable scalp, saved ears/paint and implant footprints. The
% output contains world-space notch directions, local yaw, routes and a QC PNG.
% This does not alter STLs or add cable guides. Cup cap integration is separate.
%
% Options: outputFile, skinCacheFile, earExclusionFile, implantExclusionFile,
% electrodeNames, routingOptions (planScalpWireRoutes settings), force,
% failOnUnroutable (true), showFigures (true), saveFigures (true), verbose.
    if nargin<1 || isempty(layoutOrReport), error('acsPlanEegWireRouting:Input','Provide a saved final layout or manufacturing report.'); end
    repo=fileparts(fileparts(mfilename('fullpath')));
    setNHPulsePath('repoRoot',repo,'includeExternal',false,'savePath',false,'verbose',false);
    p=inputParser;
    addParameter(p,'outputFile','',@text);
    addParameter(p,'skinCacheFile','',@text);
    addParameter(p,'earExclusionFile','',@text);
    addParameter(p,'implantExclusionFile',{},@(x) iscell(x)||isstring(x)||ischar(x));
    addParameter(p,'electrodeNames',{},@(x) iscell(x)||isstring(x));
    addParameter(p,'routingOptions',struct(),@isstruct);
    addParameter(p,'force',false,@boolean);
    addParameter(p,'failOnUnroutable',true,@boolean);
    addParameter(p,'showFigures',true,@boolean);
    addParameter(p,'saveFigures',true,@boolean);
    addParameter(p,'verbose',true,@boolean);
    parse(p,varargin{:}); opts=p.Results;
    sourceFile='';
    if ischar(layoutOrReport)||isstring(layoutOrReport)
        sourceFile=absolute(char(layoutOrReport)); layout=readReport(sourceFile);
    else
        layout=layoutOrReport;
    end
    if ~isstruct(layout)||~all(isfield(layout,{'names','layoutCoordinatesMm'}))
        error('acsPlanEegWireRouting:Layout','Expected a finalized layout with names and print-frame coordinates.');
    end
    names=cellstr(layout.names(:)); coords=double(layout.layoutCoordinatesMm);
    if isfield(layout,'coordinateFrame') && ~strcmp(layout.coordinateFrame,'capMakerPrintMm')
        error('acsPlanEegWireRouting:Frame','Final layout must use capMakerPrintMm.');
    end
    lift=getField(getField(layout,'tpeAssemblyBedLift',struct()),'zShiftMm',0);
    if isfield(layout,'modelLayoutCoordinatesMm')
        coords=double(layout.modelLayoutCoordinatesMm);
    elseif lift~=0
        coords=coords-[0 0 lift];
    end
    validateattributes(coords,{'numeric'},{'size',[numel(names),3],'finite','real'});
    rows=eegRows(layout,names,opts.electrodeNames);
    if isempty(rows), error('acsPlanEegWireRouting:NoEeg','No EEG sites found. Supply a final EEG layout or explicit electrodeNames.'); end
    [TR,cache,skin]=readScalp(layout,opts.skinCacheFile);
    obs=struct('sphereCentersMm',zeros(0,3),'sphereRadiiMm',zeros(0,1), ...
        'cylinderCentersMm',zeros(0,2),'cylinderRadiiMm',zeros(0,1),'polygonsXY',{{}});
    inputFiles={sourceFile,cache}; warnings={}; ear=struct();
    if ~isempty(opts.earExclusionFile)
        ear=readReport(char(opts.earExclusionFile)); inputFiles{end+1}=absolute(char(opts.earExclusionFile));
    elseif isfield(layout,'earExclusions'), ear=layout.earExclusions;
    end
    painted=zeros(0,3); excluded=[];
    if ~isempty(fieldnames(ear))
        if isfield(ear,'coordinateFrame') && ~strcmp(ear.coordinateFrame,'capMakerPrintMm')
            error('acsPlanEegWireRouting:Frame','Ear exclusions are not in capMakerPrintMm.');
        end
        if isfield(ear,'source') && isfield(ear.source,'file') && ~isempty(ear.source.file) && ...
                ~isempty(cache) && ~sameFile(ear.source.file,cache)
            original=readReport(ear.source.file);
            if ~isfield(original,'TRskin') || ~isequal(original.TRskin.Points,TR.Points)
                error('acsPlanEegWireRouting:Frame','Ear exclusions reference a different scalp. Reapply them to the current printable scalp first.');
            end
        end
        obs.sphereCentersMm=getField(ear,'exclusionCenters',zeros(0,3));
        obs.sphereRadiiMm=getField(ear,'exclusionRadiusMM',zeros(0,1));
        painted=getField(ear,'paintedExclusionCoordinatesMm',getField(ear,'customExclusionCoordinatesMm',zeros(0,3)));
        if isempty(painted), excluded=getField(ear,'customExclusionVertexInd',getField(ear,'paintedExclusionVertex',[])); end
        if isfield(ear,'outputFile')&&isfile(ear.outputFile), inputFiles{end+1}=ear.outputFile; end
    end
    implantFiles=fileList(opts.implantExclusionFile);
    if isempty(implantFiles) && isfield(layout,'options') && isfield(layout.options,'implantExclusionFile')
        implantFiles=fileList(layout.options.implantExclusionFile);
    end
    if ~isempty(implantFiles)
        for k=1:numel(implantFiles)
            if isempty(implantFiles{k}), continue; end
            implant=readReport(implantFiles{k});
            if isfield(implant,'exclusion'), implant=implant.exclusion; end
            obs.polygonsXY=[obs.polygonsXY;implantPolygons(implant)];
            inputFiles{end+1}=absolute(implantFiles{k}); %#ok<AGROW>
        end
    elseif isfield(layout,'implantExclusions') && ~isempty(layout.implantExclusions)
        for k=1:numel(layout.implantExclusions)
            item=layout.implantExclusions(k);
            if isfield(item,'file')&&~isempty(item.file)
                implant=readReport(item.file); inputFiles{end+1}=absolute(item.file); %#ok<AGROW>
            else
                implant=item;
            end
            obs.polygonsXY=[obs.polygonsXY;implantPolygons(implant)];
        end
    end
    % Placement circles are a conservative fallback, not a hull of painted points.
    target=getField(layout,'eegTargetOptions',getField(layout,'targetOptions',struct()));
    centers=getField(target,'exclusionCenters',zeros(0,3)); radii=getField(target,'exclusionRadiusMM',[]);
    if ~isempty(centers)
        if isscalar(radii), radii=repmat(radii,size(centers,1),1); end
        if numel(radii)~=size(centers,1), error('acsPlanEegWireRouting:Exclusions','Saved placement radii do not match centers.'); end
        for k=1:size(centers,1)
            isHolder=any(vecnorm(coords-centers(k,:),2,2)<1e-5);
            isEar=any(vecnorm(obs.sphereCentersMm-centers(k,:),2,2)<1e-5);
            if ~isHolder && ~isEar
                obs.cylinderCentersMm(end+1,:)=centers(k,1:2);
                obs.cylinderRadiiMm(end+1,1)=radii(k);
            end
        end
        if ~isempty(obs.cylinderRadiiMm)
            warnings{end+1}='Unclassified placement exclusions are conservative vertical cylinders; provide implant files for precise footprints.';
        end
    end
    if isempty(fieldnames(ear))
        diagnostic=getField(layout,'targetDiagnostics',struct());
        excluded=getField(diagnostic,'customExclusionVertexInd',[]);
        diagnosticCenters=getField(diagnostic,'customExclusionCenters',zeros(0,3));
        diagnosticRadii=getField(diagnostic,'customExclusionRadiusMM',[]);
        if ~isempty(diagnosticCenters)
            obs.cylinderCentersMm=[obs.cylinderCentersMm;diagnosticCenters(:,1:2)];
            obs.cylinderRadiiMm=[obs.cylinderRadiiMm;diagnosticRadii(:)];
            warnings{end+1}='Saved diagnostic exclusions are treated as vertical cylinders because no ear file was supplied.';
        end
    end
    if ~isempty(painted)
        validateattributes(painted,{'numeric'},{'2d','ncols',3,'finite','real'});
        for k=1:size(painted,1)
            [distance,row]=min(vecnorm(TR.Points-painted(k,:),2,2));
            if distance>3, error('acsPlanEegWireRouting:PaintFrame','Painted points do not match this scalp within 3 mm. Reapply exclusions.'); end
            excluded(end+1,1)=row; %#ok<AGROW>
        end
        excluded=unique(excluded);
    end
    config=opts.routingOptions;
    if ~isfield(config,'anteriorAxisMm')
        diagnostic=getField(layout,'targetDiagnostics',struct());
        if isfield(diagnostic,'anatomicalAnteriorAxisMm')
            config.anteriorAxisMm=diagnostic.anatomicalAnteriorAxisMm;
            config.lateralAxisMm=diagnostic.symmetryPlaneNormalMm;
            config.superiorAxisMm=diagnostic.anatomicalSuperiorAxisMm;
            config.midlinePointMm=diagnostic.symmetryPlanePointMm; frameSource='savedAnatomicalLandmarks';
        elseif isfield(skin,'meta')&&isfield(skin.meta,'align')&&isfield(skin.meta.align,'R')&&isfield(skin.meta,'print')
            R=double(skin.meta.print.T_world2print(1:3,1:3))*double(skin.meta.align.R);
            config.anteriorAxisMm=(R*[0;1;0])'; config.lateralAxisMm=(R*[1;0;0])'; config.superiorAxisMm=(R*[0;0;1])';
            frameSource='scalpMetadataRasAxes';
        else
            frameSource='explicitPrintAxesAssumption';
            warnings{end+1}='No anatomical frame metadata: assumes print +Y anterior, +X right, +Z superior. Override routingOptions axes if needed.';
        end
    else
        frameSource='explicitAxes';
    end
    if isfield(config,'excludedVertices')
        extra=config.excludedVertices;
        if islogical(extra)
            if numel(extra)~=size(TR.Points,1), error('acsPlanEegWireRouting:Exclusions','Extra exclusion mask must match the mesh.'); end
            extra=find(extra);
        end
        excluded=unique([excluded(:);extra(:)]);
    end
    config.excludedVertices=excluded;
    if isfield(layout,'holderInfo') && numel(layout.holderInfo)==numel(names)
        normals=vertcat(layout.holderInfo(rows).surfaceNormal);
        if ~isfield(config,'siteNormalsMm'), config.siteNormalsMm=normals; end
    end
    others=setdiff((1:numel(names))',rows);
    manufacturing=getField(layout,'options',struct());
    otherRadius=getField(manufacturing,'holderOutsideDiaMm',14.3)/2;
    otherHeight=getField(manufacturing,'holderHeightMm',3);
    otherRadii=repmat(otherRadius,numel(others),1);
    if ~isempty(others)
        N=vertexNormal(TR);
        for k=1:numel(others)
            [~,row]=min(vecnorm(TR.Points-coords(others(k),:),2,2));
            normal=N(row,:); normal=normal/max(norm(normal),eps);
            otherRadii(k)=otherRadius+otherHeight*norm(normal(1:2));
        end
    end
    args=options(config);
    if opts.verbose, fprintf('Planning %d EEG leads on %d scalp vertices.\n',numel(rows),size(TR.Points,1)); end
    out=planScalpWireRoutes(TR,coords(rows,:),args{:},'names',names(rows), ...
        'obstacles',obs,'otherHolderCentersMm',coords(others,:), ...
        'otherHolderRadiiMm',otherRadii,'verbose',opts.verbose);
    out.coordinateFrame='capMakerPrintMm'; out.frameSource=frameSource;
    out.manufacturingBedLiftMm=[0 0 lift]; out.createdOn=char(datetime('now'));
    out.source=struct('reportFile',sourceFile,'skinCacheFile',cache, ...
        'meshSha256',meshHash(TR),'inputFiles',{unique(inputFiles(~cellfun(@isempty,inputFiles)),'stable')});
    out.sourceBedLiftRemovedMm=lift;
    out.surfaceMesh=struct('Points',TR.Points,'ConnectivityList',TR.ConnectivityList);
    out.warnings=warnings;
    file=char(opts.outputFile);
    if isempty(file)
        if isempty(sourceFile), folder=fullfile(pwd,'outputs','wireRouting'); else, folder=fileparts(sourceFile); end
        file=fullfile(folder,'eeg_wire_routing.mat');
    end
    file=absolute(file); [folder,stem,extension]=fileparts(file);
    if ~strcmpi(extension,'.mat'), error('acsPlanEegWireRouting:Output','outputFile must end in .mat.'); end
    out.outputFile=file; out.jsonFile=fullfile(folder,[stem '.json']);
    out.qcFile=''; if opts.saveFigures, out.qcFile=fullfile(folder,[stem '_qc.png']); end
    outputs={file,out.jsonFile}; if ~isempty(out.qcFile), outputs{end+1}=out.qcFile; end
    if ~opts.force && any(cellfun(@isfile,outputs)), error('acsPlanEegWireRouting:OutputExists','Plan exists; choose another outputFile or use force=true.'); end
    if ~isfolder(folder), mkdir(folder); end
    data=out; save(file,'data','-v7.3');
    json=rmfield(data,'surfaceMesh'); writeJson(out.jsonFile,json);
    if opts.showFigures||opts.saveFigures
        fig=acsInspectEegWireRouting(out,'visible',onOff(opts.showFigures));
        if opts.saveFigures, exportgraphics(fig,out.qcFile,'Resolution',180); end
        if opts.showFigures, out.figure=fig; else, close(fig); end
    end
    if opts.verbose
        fprintf('  bundle exit: [%.1f %.1f %.1f] mm; %d/%d leads routed.\n',out.exitPointMm,nnz(strcmp({out.routes.status},'routed')),numel(rows));
        for k=find(~strcmp({out.routes.status},'routed'))
            fprintf('  NOT ROUTED %s: %s\n',out.routes(k).name,out.routes(k).reason);
        end
        fprintf('  saved: %s\n',file);
        for k=1:numel(warnings), warning('acsPlanEegWireRouting:Assumption','%s',warnings{k}); end
    end
    if ~out.passed && opts.failOnUnroutable
        bad=~strcmp({out.routes.status},'routed');
        error('acsPlanEegWireRouting:Unroutable','No safe route for %s. Partial diagnostics saved to %s. No unsafe notch direction was assigned.',strjoin({out.routes(bad).name},', '),file);
    end
end
function [TR,cache,skin]=readScalp(layout,override)
    cache=char(override); skin=struct();
    if isempty(cache)&&isfield(layout,'layout')&&isfield(layout.layout,'skin'), cache=getField(layout.layout.skin,'cacheFile',''); end
    if isempty(cache)&&isfield(layout,'options'), cache=getField(layout.options,'skinSourceCacheFile',getField(layout.options,'skinCacheFile','')); end
    if isempty(cache)&&isfield(layout,'skinSource'), cache=getField(layout.skinSource,'cacheFile',''); end
    if ~isempty(cache)
        cache=absolute(cache); skin=readReport(cache);
        if ~isfield(skin,'TRskin'), error('acsPlanEegWireRouting:Scalp','Skin cache has no TRskin.'); end
        TR=skin.TRskin;
    elseif isfield(layout,'meshes')&&isfield(layout.meshes,'skin')
        TR=layout.meshes.skin;
    elseif isfield(layout,'TRskin')
        TR=layout.TRskin;
    else
        error('acsPlanEegWireRouting:Scalp','Supply skinCacheFile or a report containing its printable scalp.');
    end
    if ~isa(TR,'triangulation'), TR=triangulation(TR.ConnectivityList,TR.Points); end
    if isempty(cache)
        lift=getField(getField(layout,'tpeAssemblyBedLift',struct()),'zShiftMm',0);
        if lift~=0, TR=triangulation(TR.ConnectivityList,TR.Points-[0 0 lift]); end
    end
end
function rows=eegRows(layout,names,explicit)
    if ~isempty(explicit)
        [ok,rows]=ismember(cellstr(explicit(:)),names); if ~all(ok), error('acsPlanEegWireRouting:Names','Unknown requested electrode.'); end
    elseif isfield(layout,'siteRoles') && numel(layout.siteRoles)==numel(names)
        rows=find(strcmpi(layout.siteRoles,'EEG'));
    elseif isfield(layout,'eegNames')
        rows=find(ismember(names,cellstr(layout.eegNames(:))));
    else
        rows=find(contains(lower(string(names)),'eeg'));
    end
    rows=rows(:);
end
function polygons=implantPolygons(value)
    if isfield(value,'exclusion'), value=value.exclusion; end
    if ~isfield(value,'coordinateFrame')||~strcmp(value.coordinateFrame,'capMakerPrintMm')
        error('acsPlanEegWireRouting:Frame','Implant keepout must explicitly use capMakerPrintMm.');
    end
    P=[];
    if isfield(value,'keepoutPoly')&&~isempty(value.keepoutPoly), P=value.keepoutPoly;
    elseif isfield(value,'footprintPoly')&&~isempty(value.footprintPoly), P=value.footprintPoly;
    elseif isfield(value,'keepoutPolyX')&&isfield(value,'keepoutPolyY'), P=polyshape(value.keepoutPolyX,value.keepoutPolyY);
    elseif isfield(value,'keepoutBoundaryMm')&&size(value.keepoutBoundaryMm,1)>=3
        B=value.keepoutBoundaryMm; P=polyshape(B(:,1),B(:,2));
    end
    if isempty(P)||~isa(P,'polyshape')||area(P)<=eps
        error('acsPlanEegWireRouting:Implant','No valid ordered footprint in an implant keepout; regenerate it rather than guessing a polygon.');
    end
    P=regions(rmholes(P)); polygons=cell(numel(P),1);
    for k=1:numel(P), polygons{k}=P(k).Vertices; end
end
function value=readReport(file)
    if ~isfile(file), error('acsPlanEegWireRouting:MissingInput','Required input not found: %s',file); end
    S=acsLoadDataReport(file);
    preferred={'data','outForSave','out','outSaved','outToSave','exclusion'};
    if isfield(S,'TRskin'), value=S; return; end
    for k=1:numel(preferred), if isfield(S,preferred{k})&&isstruct(S.(preferred{k})), value=S.(preferred{k}); return; end; end
    if isstruct(S), value=S; else, error('acsPlanEegWireRouting:Report','Not a supported data report.'); end
end
function args=options(S)
    fields=fieldnames(S); args=cell(1,2*numel(fields));
    for k=1:numel(fields), args(2*k-1:2*k)={fields{k},S.(fields{k})}; end
end
function files=fileList(value)
    if ischar(value), files={value}; else, files=cellstr(value(:)); end
    files=files(~cellfun(@isempty,files));
end
function value=meshHash(TR)
    hash=java.security.MessageDigest.getInstance('SHA-256');
    hash.update(typecast(double(size(TR.Points)),'int8'));
    hash.update(typecast(double(TR.Points(:)),'int8'));
    hash.update(typecast(double(TR.ConnectivityList(:)),'int8'));
    value=lower(reshape(dec2hex(typecast(hash.digest(),'uint8'),2)',1,[]));
end
function writeJson(file,value)
    fid=fopen(file,'w','n','UTF-8'); if fid<0, error('acsPlanEegWireRouting:Write','Cannot write %s.',file); end
    guard=onCleanup(@() fclose(fid)); fprintf(fid,'%s\n',jsonencode(value,'PrettyPrint',true));
end
function value=getField(S,key,default), value=default; if isfield(S,key)&&~isempty(S.(key)), value=S.(key); end; end
function file=absolute(file), file=char(java.io.File(char(file)).getCanonicalPath()); end
function tf=sameFile(a,b), if ispc, tf=strcmpi(absolute(a),absolute(b)); else, tf=strcmp(absolute(a),absolute(b)); end; end
function tf=text(x), tf=ischar(x)||(isstring(x)&&isscalar(x)); end
function tf=boolean(x), tf=islogical(x)&&isscalar(x); end
function value=onOff(tf), value='off'; if tf, value='on'; end; end
