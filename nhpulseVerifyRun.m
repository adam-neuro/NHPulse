function report=nhpulseVerifyRun(context,varargin)
% NHPULSEVERIFYRUN Verify a completed cap and its actual manifest ancestry.
% Optional fit checks, implants, and growth are not obligatory products.
    p=inputParser; addParameter(p,'verbose',true,@islogical); parse(p,varargin{:});
    manifest=nhpulseLoadManifest(context.manifestFile);
    checked=nhpulseCheckManifest(manifest,'verifyContent',true,'verbose',false);
    keys={'anatomy','segmentation','printable-scalp','combined-layout', ...
        'manufacturing-design','tpe-stl','pla-stl'};
    indices=[];
    for i=1:numel(keys)
        index=find(strcmp({manifest.artifacts.artifactId},keys{i}),1);
        if isempty(index)
            for j=1:numel(manifest.artifacts)
                metadata=manifest.artifacts(j).metadata;
                if isfield(metadata,'artifactKey') && strcmp(metadata.artifactKey,keys{i})
                    index=j; break;
                end
            end
        end
        if isempty(index)
            error('nhpulseVerifyRun:MissingProducts','Selected run is missing required artifact "%s". Complete this run through Manufacturing.',keys{i});
        end
        indices(end+1)=index; %#ok<AGROW>
    end
    % Walk only the accepted products' ancestry, not unrelated older attempts.
    cursor=1;
    while cursor<=numel(indices)
        parents=manifest.artifacts(indices(cursor)).parents;
        for j=1:numel(parents)
            index=find(strcmp({manifest.artifacts.artifactId},parents(j).artifactId),1);
            if ~isempty(index) && ~ismember(index,indices), indices(end+1)=index; end %#ok<AGROW>
        end
        cursor=cursor+1;
    end
    checks=checked.checks(indices);
    for i=1:numel(checks)
        if ~strcmp(checks(i).status,'current')
            error('nhpulseVerifyRun:ArtifactNotCurrent','Artifact %s is %s: %s', ...
                checks(i).artifactId,checks(i).status,strjoin(checks(i).messages,'; '));
        end
        info=dir(checks(i).path);
        if isempty(info) || info.bytes==0
            error('nhpulseVerifyRun:EmptyProduct','Empty or missing artifact: %s',checks(i).artifactId);
        end
        [~,~,ext]=fileparts(checks(i).path);
        if strcmpi(ext,'.mat')
            variables=whos('-file',checks(i).path);
            if isempty(variables), error('nhpulseVerifyRun:EmptyMat','Empty MAT artifact: %s',checks(i).artifactId); end
        end
    end
    % The montage's direct lead-field parent is authoritative, not current UI settings.
    combined=manifest.artifacts(indices(4));
    montage=parentOfType(combined,'nhpulse.optimizedMontage',manifest);
    mode='none'; modeSource='no stimulation montage (EEG-only)';
    if isempty(montage)
        handle=nhpulseResolveArtifact(context,combined.artifactId,'verifyContent',false);
        value=nhpulseServiceInternal('loadValue',handle);
        if ~isstruct(value) || ~isfield(value,'siteRoles') || isempty(value.siteRoles) || ...
                ~all(strcmpi(cellstr(value.siteRoles),'EEG'))
            error('nhpulseVerifyRun:MissingMontage','Only a confirmed EEG-only layout may omit the stimulation montage.');
        end
    else
        lf=parentOfType(montage,'nhpulse.leadField',manifest);
        if isempty(lf), error('nhpulseVerifyRun:MissingLeadField','The accepted montage has no lead-field parent.'); end
        handle=nhpulseResolveArtifact(context,lf.artifactId,'verifyContent',false);
        value=nhpulseServiceInternal('loadValue',handle);
        [ready,missing]=nhpulseLeadFieldProductsAvailable(value);
        if ~ready
            error('nhpulseVerifyRun:IncompleteLeadField','Missing solver products: %s',strjoin(missing,'; '));
        end
        [folder,stem]=fileparts(value.t1File);
        options=load(fullfile(folder,[stem '_' value.simulationTag '_roastOptions.mat']),'opt');
        if ~isfield(options,'opt'), error('nhpulseVerifyRun:BadLeadField','Saved solve options are missing.'); end
        opt=options.opt;
        isDummy=isfield(opt,'dummy') && isequal(opt.dummy,true);
        if isfield(opt,'leadField') && isstruct(opt.leadField) && isfield(opt.leadField,'dummy')
            isDummy=isDummy || isequal(opt.leadField.dummy,true);
        end
        if isDummy, mode='dummy'; else, mode='roast'; end
        for flag={'approximateLeadField','surrogateExpandedLeadField'}
            if isfield(opt,flag{1}) && isequal(opt.(flag{1}),true), mode='approximate'; end
        end
        if isfield(lf.metadata,'mode') && ~strcmpi(char(lf.metadata.mode),mode)
            error('nhpulseVerifyRun:ModeMismatch','Lead-field manifest mode disagrees with saved solver options.');
        end
        modeSource='accepted montage lead-field options';
    end
    subject=manifest.runId;
    if isfield(manifest.metadata,'subjectId'), subject=char(manifest.metadata.subjectId); end
    report=struct('type','nhpulseRunVerification','passed',true,'runId',manifest.runId, ...
        'subjectId',subject,'leadFieldMode',mode,'modeSource',modeSource, ...
        'nRequired',numel(checks),'nRequiredPassed',numel(checks),'checks',checks);
    if p.Results.verbose
        fprintf('Completed-run verification: PASS (%d artifacts and dependencies); lead field: %s.\n',numel(checks),mode);
    end
end

function artifact=parentOfType(child,type,manifest)
    artifact=[];
    for i=1:numel(child.parents)
        index=find(strcmp({manifest.artifacts.artifactId},child.parents(i).artifactId),1);
        if ~isempty(index) && strcmp(manifest.artifacts(index).type,type)
            if ~isempty(artifact), error('nhpulseVerifyRun:AmbiguousParent','Multiple %s parents require explicit review.',type); end
            artifact=manifest.artifacts(index);
        end
    end
end
