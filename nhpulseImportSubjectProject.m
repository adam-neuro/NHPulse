function output=nhpulseImportSubjectProject(projectRoot,inputs,varargin)
% NHPULSEIMPORTSUBJECTPROJECT Copy aligned real-subject inputs into a new run.
% inputs: t1File, maskFile; optional surfaceMaskFile and phoneScanFile (mm PLY).
% Existing project contents and source files are never overwritten. This imports
% prepared NIfTI anatomy/labels; it does not perform DICOM conversion or SPM segmentation.
    p=inputParser;
    addParameter(p,'subjectId','subject',@isText);
    addParameter(p,'runLabel','Real-subject cap',@isText);
    addParameter(p,'runId','',@isText);
    parse(p,varargin{:}); opts=p.Results;
    subject=char(opts.subjectId);
    if isempty(regexp(subject,'^[A-Za-z0-9][A-Za-z0-9_-]*$','once'))
        error('nhpulseImportSubjectProject:BadSubject','Use letters, numbers, underscores or hyphens for the subject ID.');
    end
    if isempty(strtrim(char(opts.runLabel))), error('nhpulseImportSubjectProject:BadLabel','Enter a run name.'); end
    source=struct();
    for key={'t1File','maskFile','surfaceMaskFile','phoneScanFile'}
        name=key{1}; source.(name)='';
        if isfield(inputs,name), source.(name)=char(inputs.(name)); end
        if isempty(source.(name))
            if ismember(name,{'t1File','maskFile'}), error('nhpulseImportSubjectProject:MissingInput','Select %s.',name); end
            continue;
        end
        source.(name)=nhpulseManifestInternal('canonicalPath',source.(name));
        if ~isfile(source.(name)), error('nhpulseImportSubjectProject:MissingInput','File not found: %s',source.(name)); end
        [~,~,ext]=fileparts(source.(name));
        expected='.nii'; if strcmp(name,'phoneScanFile'), expected='.ply'; end
        if ~strcmpi(ext,expected), error('nhpulseImportSubjectProject:Format','%s must be an uncompressed %s file.',name,expected); end
        if strcmp(expected,'.nii'), requireMillimeters(source.(name)); end
    end
    acsReportOperationProgress('Checking anatomy, label values, and voxel-to-world alignment...');
    [image,V]=nhpulseReadNiftiVolume(source.t1File);
    linear=V.mat(1:3,1:3);
    if any(diag(linear)<=0) || max(abs(linear(:)-reshape(diag(diag(linear)),[],1)))>1e-5
        error('nhpulseImportSubjectProject:Orientation','Import prepared axis-aligned RAS anatomy/labels, not an oblique or differently oriented volume. Reorient/resample before import.');
    end
    if ndims(image)>3 || any(~isfinite(image(:))), error('nhpulseImportSubjectProject:BadAnatomy','T1 must be a finite 3-D image.'); end
    clear image;
    [labels,M]=nhpulseReadNiftiVolume(source.maskFile);
    assertGrid(V,M);
    if any(~isfinite(labels(:)) | labels(:)<0 | labels(:)>6 | labels(:)~=round(labels(:))) || ~any(labels(:)==5)
        error('nhpulseImportSubjectProject:BadLabels','Use original ROAST hard labels 0-6, including skin label 5 (not tissue probabilities or an implant-modified mask).');
    end
    clear labels;
    if ~isempty(source.surfaceMaskFile)
        [head,H]=nhpulseReadNiftiVolume(source.surfaceMaskFile); assertGrid(V,H);
        if any(~isfinite(head(:))) || ~any(head(:)>0), error('nhpulseImportSubjectProject:BadHeadMask','The surface mask must be finite and nonempty.'); end
        clear head;
    end
    projectRoot=nhpulseManifestInternal('canonicalPath',projectRoot);
    repo=fileparts(mfilename('fullpath'));
    if strcmpi(projectRoot,repo) || isfolder(fullfile(projectRoot,'.git'))
        error('nhpulseImportSubjectProject:SoftwareFolder','Choose a data folder, not the repository root.');
    end
    if ~isfolder(projectRoot), mkdir(projectRoot); end
    m=nhpulseCreateManifest(projectRoot,char(opts.runLabel),'runId',char(opts.runId));
    context=nhpulseCreateProjectContext(projectRoot,m.runId); m.runId=context.runId;
    runFolder=fullfile(projectRoot,'artifacts',context.runId);
    if isfile(context.manifestFile)||isfolder(runFolder), error('nhpulseImportSubjectProject:RunExists','This run already exists. Choose a new run ID.'); end
    folder=fullfile(runFolder,'inputs'); mkdir(folder);
    copies=struct(); names=fieldnames(source);
    stems=struct('t1File','T1.nii','maskFile','originalLabels.nii', ...
        'surfaceMaskFile','headSurfaceMask.nii','phoneScanFile','phoneScan.ply');
    for i=1:numel(names)
        key=names{i}; copies.(key)=''; if isempty(source.(key)), continue; end
        acsReportOperationProgress(['Copying and verifying ' key '...']);
        before=nhpulseManifestInternal('fingerprint',source.(key),'sha256');
        target=fullfile(folder,stems.(key)); [ok,message]=copyfile(source.(key),target);
        if ~ok, error('nhpulseImportSubjectProject:CopyFailed','%s',message); end
        after=nhpulseManifestInternal('fingerprint',target,'sha256');
        if ~nhpulseManifestInternal('fingerprintsEqual',before,after)
            error('nhpulseImportSubjectProject:CopyMismatch','Copy verification failed: %s',target);
        end
        copies.(key)=target;
    end
    m.metadata=struct('subjectId',subject,'workflow','realSubjectApplication', ...
        'configurationPreset','realSubject','leadFieldMode','roast', ...
        'usePhoneScan',~isempty(copies.phoneScanFile),'sourceInputs',source);
    [m,a]=register(m,'anatomy','nhpulse.anatomy',copies.t1File,{});
    [m,s]=register(m,'segmentation','nhpulse.segmentation',copies.maskFile,nhpulseArtifactRef(a));
    if ~isempty(copies.surfaceMaskFile), [m,~]=register(m,'head-surface-mask','nhpulse.surfaceMask',copies.surfaceMaskFile,nhpulseArtifactRef(s)); end
    if ~isempty(copies.phoneScanFile), [m,~]=register(m,'phone-scan','nhpulse.phoneScan',copies.phoneScanFile,{}); end
    files=nhpulseSaveManifest(m);
    context=nhpulseCreateProjectContext(projectRoot,m.runId,'runLabel',m.runLabel,'metadata',m.metadata,'manifestFile',files.mat);
    output=struct('context',context,'manifestFiles',files,'inputs',copies,'runFolder',runFolder);
end
function requireMillimeters(file)
    fid=fopen(file,'rb');
    if fid<0, error('nhpulseImportSubjectProject:ReadFailed','Cannot read %s',file); end
    cleanup=onCleanup(@() fclose(fid));
    fseek(fid,123,'bof'); units=fread(fid,1,'*uint8');
    if isempty(units) || bitand(units,uint8(7))~=2
        error('nhpulseImportSubjectProject:Units','NIfTI spatial units must explicitly be millimeters: %s',file);
    end
end
function [m,a]=register(m,key,type,path,parents)
    [m,a]=nhpulseRegisterArtifact(m,type,path,'artifactId',key,'parents',parents, ...
        'label',key,'metadata',struct('artifactKey',key));
end
function assertGrid(a,b)
    if ~isequal(a.dim(1:3),b.dim(1:3)) || max(abs(a.mat(:)-b.mat(:)))>1e-4
        error('nhpulseImportSubjectProject:GridMismatch','Anatomy, tissue labels, and surface mask must have the same dimensions and voxel-to-world transform. Resample/alignment must be performed before import.');
    end
end
function tf=isText(x), tf=ischar(x)||(isstring(x)&&isscalar(x)); end
