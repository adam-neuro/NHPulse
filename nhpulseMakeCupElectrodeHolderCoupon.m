function out=nhpulseMakeCupElectrodeHolderCoupon(varargin)
% NHPULSEMAKECUPELECTRODEHOLDERCOUPON Export a small TPE-only cup fit test.
% out=nhpulseMakeCupElectrodeHolderCoupon('cupDiameterMm',6)
% out=nhpulseMakeCupElectrodeHolderCoupon('preset','reinforced10')
% Use 10 or another measured diameter without scaling wall/fit clearances.
% Geometry options: cupDepthMm (prototype 2), radialClearanceMm (0.15),
% wallThicknessMm (1.4), retentionOverlapMm (0.25), backOverlapMm (0.65),
% lipHeightMm (0.5), wireSlotWidthMm (1.8), angularSegments (96).
% Additional geometry: scalpOpeningDiameterMm, backOpeningDiameterMm,
% backDeckThicknessMm, wireSlotReferenceDiameterMm, wireExitAngleDeg.
% Output options: preset ('original'/'reinforced10'), outputDir, tag, force,
% showFigures, saveFigures, verbose. Geometry overrides beat the preset.
    repo=fileparts(mfilename('fullpath'));
    setNHPulsePath('repoRoot',repo,'includeExternal',false,'savePath',false,'verbose',false);
    p=inputParser; p.KeepUnmatched=true;
    addParameter(p,'preset','original',@textScalar);
    addParameter(p,'outputDir','',@textScalar);
    addParameter(p,'tag','',@textScalar);
    addParameter(p,'force',false,@boolean);
    addParameter(p,'showFigures',true,@boolean);
    addParameter(p,'saveFigures',true,@boolean);
    addParameter(p,'verbose',true,@boolean);
    parse(p,varargin{:}); opts=p.Results;
    opts.preset=validatestring(opts.preset,{'original','reinforced10'});
    parameters=struct();
    if strcmp(opts.preset,'reinforced10')
        parameters=struct('cupDiameterMm',10,'wallThicknessMm',2, ...
            'scalpOpeningDiameterMm',5,'backOpeningDiameterMm',6.7, ...
            'backDeckThicknessMm',1,'wireSlotReferenceDiameterMm',8.7);
    end
    fields=fieldnames(p.Unmatched);
    if any(strcmpi(fields,'retentionOverlapMm')) && ~any(strcmpi(fields,'scalpOpeningDiameterMm')) && ...
            isfield(parameters,'scalpOpeningDiameterMm')
        parameters=rmfield(parameters,'scalpOpeningDiameterMm');
    end
    if any(strcmpi(fields,'backOverlapMm')) && ~any(strcmpi(fields,'backOpeningDiameterMm')) && ...
            isfield(parameters,'backOpeningDiameterMm')
        parameters=rmfield(parameters,'backOpeningDiameterMm');
    end
    for i=1:numel(fields)
        old=fieldnames(parameters); found=find(strcmpi(old,fields{i}),1);
        name=fields{i}; if ~isempty(found), name=old{found}; end
        parameters.(name)=p.Unmatched.(fields{i});
    end
    fields=fieldnames(parameters); args=cell(1,2*numel(fields));
    for i=1:numel(fields), args(2*i-1:2*i)={fields{i},parameters.(fields{i})}; end
    [TR,geometry]=makeCupElectrodeHolder(args{:});
    if isempty(opts.tag)
        opts.tag=sprintf('cup_%gmm',geometry.options.cupDiameterMm);
        if strcmp(opts.preset,'reinforced10'), opts.tag=[opts.tag '_reinforced_v01']; end
    end
    tag=char(opts.tag);
    if isempty(regexp(tag,'^[A-Za-z0-9][A-Za-z0-9_.-]*$','once')) || contains(tag,'..')
        error('nhpulseMakeCupElectrodeHolderCoupon:BadTag','Use a filename stem without directories or dot-dot.');
    end
    if isempty(opts.outputDir), opts.outputDir=fullfile(pwd,'outputs','printerTests',tag); end
    folder=char(java.io.File(char(opts.outputDir)).getCanonicalPath());
    out=struct('schema','nhpulse.printerTest','schemaVersion',1,'kind','cupHolderCoupon', ...
        'createdOn',char(datetime('now')),'preset',opts.preset,'outputDir',folder, ...
        'tpeStlFile',fullfile(folder,[tag '_tpe.stl']), ...
        'reportMat',fullfile(folder,[tag '_report.mat']), ...
        'reportJson',fullfile(folder,[tag '_report.json']),'qcFigure','', ...
        'geometry',geometry,'mesh',TR);
    products={out.tpeStlFile,out.reportMat,out.reportJson};
    if opts.saveFigures
        out.qcFigure=fullfile(folder,[tag '_preview.png']); products{end+1}=out.qcFigure;
    end
    if ~opts.force && any(cellfun(@isfile,products))
        error('nhpulseMakeCupElectrodeHolderCoupon:OutputExists', ...
            'Coupon output already exists. Choose another tag/outputDir or set force=true.');
    end
    if ~isfolder(folder), mkdir(folder); end
    stlwrite_boxsafe(TR,out.tpeStlFile);
    if opts.showFigures || opts.saveFigures
        visible='off'; if opts.showFigures, visible='on'; end
        fig=acsFigure('Name','NHPulse cup-electrode holder fit test', ...
            'Color','w','Visible',visible,'Position',[100 100 950 480]);
        guard=onCleanup(@() closeHidden(fig,opts.showFigures));
        for k=1:2
            ax=subplot(1,2,k,'Parent',fig);
            trisurf(TR,'Parent',ax,'FaceColor',[0.12 0.55 0.65],'EdgeColor','none');
            axis(ax,'equal'); axis(ax,'vis3d'); grid(ax,'on');
            xlabel(ax,'X (mm)'); ylabel(ax,'Y (mm)'); zlabel(ax,'Z (mm)');
            if k==1
                view(ax,35,30);
                title(ax,sprintf('Back: %g mm opening; %g mm deck',geometry.backOpeningDiameterMm,geometry.backDeckThicknessMm));
            else
                view(ax,35,-35);
                title(ax,sprintf('Scalp-facing: %g mm opening',geometry.scalpOpeningDiameterMm));
            end
            camlight(ax,'headlight'); lighting(ax,'gouraud');
        end
        if opts.saveFigures, exportgraphics(fig,out.qcFigure,'Resolution',180); end
        clear guard;
    end
    save(out.reportMat,'out');
    report=rmfield(out,'mesh');
    fid=fopen(out.reportJson,'w','n','UTF-8');
    if fid<0, error('nhpulseMakeCupElectrodeHolderCoupon:CannotWrite','Cannot write JSON report.'); end
    guard=onCleanup(@() fclose(fid)); fprintf(fid,'%s\n',jsonencode(report,'PrettyPrint',true)); clear guard;
    if opts.verbose
        fprintf('\nCup-electrode holder prototype: %g mm nominal cup\n',geometry.options.cupDiameterMm);
        fprintf('  TPE: %s\n',out.tpeStlFile);
        fprintf('  Prototype pocket depth %g mm; radial clearance %g mm. Verify actual cup fit.\n', ...
            geometry.options.cupDepthMm,geometry.options.radialClearanceMm);
    end
end
function closeHidden(fig,show)
    if ~show && isgraphics(fig), close(fig); end
end
function tf=textScalar(x), tf=ischar(x)||(isstring(x)&&isscalar(x)); end
function tf=boolean(x), tf=islogical(x)&&isscalar(x); end
