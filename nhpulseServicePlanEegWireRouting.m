function output=nhpulseServicePlanEegWireRouting(context,inputs,config)
% NHPULSESERVICEPLANEEGWIREROUTING Register obstacle-aware EEG routing.
% inputs.layout: final layout or manufacturing artifact; inputs.scalp: scalp.
% Optional anatomicalExclusion/implantExclusions override ancestor discovery.
% No applet is opened. Ordinary QC obeys showFigures/saveFigures.
    if nargin<3, config=struct(); end
    nhpulseServiceInternal('validateContext',context);
    layout=resolve(context,inputs,'layout',{'nhpulse.combinedLayout','nhpulse.manufacturingGeometry'});
    scalp=resolve(context,inputs,'scalp','nhpulse.scalpModel');
    ancestors=exclusionAncestors(context,layout.artifactId);
    ear=[]; implants=cell(0,1);
    if isfield(inputs,'anatomicalExclusion')&&~isempty(inputs.anatomicalExclusion)
        ear=nhpulseServiceInternal('resolve',context,inputs.anatomicalExclusion,'expectedType','nhpulse.exclusion');
    end
    if isfield(inputs,'implantExclusions')
        refs=inputs.implantExclusions;
        if ischar(refs)
            refs={refs};
        elseif isstring(refs)
            refs=cellstr(refs);
        elseif ~iscell(refs)
            refs=num2cell(refs);
        end
        for k=1:numel(refs), implants{end+1}=nhpulseServiceInternal('resolve',context,refs{k},'expectedType','nhpulse.exclusion'); end %#ok<AGROW>
    end
    for k=1:numel(ancestors)
        handle=nhpulseServiceInternal('resolve',context,ancestors{k},'expectedType','nhpulse.exclusion');
        value=nhpulseServiceInternal('loadValue',handle);
        if isfield(value,'exclusion'), value=value.exclusion; end
        if isfield(value,'leftCenterMm') || isfield(value,'paintedExclusionVertex') || isfield(value,'paintedExclusionCoordinatesMm')
            if isempty(ear), ear=handle; end
        elseif any(isfield(value,{'keepoutPoly','keepoutBoundaryMm','footprintPoly','keepoutPolyX'}))
            if ~isfield(inputs,'implantExclusions') && ~any(cellfun(@(h) strcmp(h.artifactId,handle.artifactId),implants))
                implants{end+1}=handle; %#ok<AGROW>
            end
        elseif isempty(ear) || ~strcmp(ear.artifactId,handle.artifactId)
            error('nhpulseWireRouting:UnknownExclusion', ...
                'Cannot safely classify ancestor keepout %s. Supply explicit anatomicalExclusion/implantExclusions or regenerate its geometry.',handle.artifactId);
        end
    end
    file=nhpulseServiceInternal('field',config,'outputFile', ...
        nhpulseServiceInternal('outputPath',context,'manufacturing','eeg_wire_routing.mat'));
    earFile=''; if ~isempty(ear), earFile=ear.path; end
    implantFiles=cellfun(@(h) h.path,implants,'UniformOutput',false);
    routing=nhpulseServiceInternal('field',config,'routingOptions',struct());
    result=acsPlanEegWireRouting(layout.path,'skinCacheFile',scalp.path, ...
        'earExclusionFile',earFile,'implantExclusionFile',implantFiles, ...
        'routingOptions',routing,'outputFile',file,'failOnUnroutable',false, ...
        'force',nhpulseServiceInternal('field',config,'force',false), ...
        'showFigures',nhpulseServiceInternal('field',config,'showFigures',true), ...
        'saveFigures',nhpulseServiceInternal('field',config,'saveFigures',true), ...
        'verbose',nhpulseServiceInternal('field',config,'verbose',true));
    if ~result.passed
        if nhpulseServiceInternal('field',config,'failOnUnroutable',true)
            error('nhpulseWireRouting:Unroutable','Some EEG leads have no safe route. Diagnostics: %s. No accepted plan was registered.',result.outputFile);
        end
        output=nhpulseServiceInternal('result','planEegWireRouting',context,result,struct('plan',[],'records',[]),config);
        return;
    end
    parents={layout.artifactKey,scalp.artifactKey}; roles={'capLayout','routingSurface'};
    if ~isempty(ear), parents{end+1}=ear.artifactKey; roles{end+1}='anatomicalExclusions'; end
    for k=1:numel(implants), parents{end+1}=implants{k}.artifactKey; roles{end+1}='implantKeepout'; end %#ok<AGROW>
    [record,handle]=nhpulseServiceInternal('record',context, ...
        nhpulseServiceInternal('field',config,'artifactKey','eeg-wire-routing'), ...
        'nhpulse.wireRoutingPlan',result.outputFile,'label','EEG lead routes and notch orientations', ...
        'parentKeys',parents,'parentRoles',roles, ...
        'metadata',struct('channelNames',{{result.routes.name}},'exitPointMm',result.exitPointMm));
    output=nhpulseServiceInternal('result','planEegWireRouting',context,result,struct('plan',handle,'records',record),config);
end
function handle=resolve(context,inputs,key,type)
    if ~isfield(inputs,key)||isempty(inputs.(key)), error('nhpulseWireRouting:Input','inputs.%s is required.',key); end
    handle=nhpulseServiceInternal('resolve',context,inputs.(key),'expectedType',type);
end
function keys=exclusionAncestors(context,id)
    manifest=nhpulseLoadManifest(context.manifestFile); records=manifest.artifacts;
    pending={id}; visited={}; keys={};
    while ~isempty(pending)
        id=pending{1}; pending(1)=[];
        if any(strcmp(visited,id)), continue; end
        visited{end+1}=id; index=find(strcmp({records.artifactId},id),1); %#ok<AGROW>
        if isempty(index), error('nhpulseWireRouting:Parent','Missing ancestor %s.',id); end
        item=records(index);
        if strcmp(item.type,'nhpulse.exclusion'), keys{end+1}=id; end %#ok<AGROW>
        pending=[pending,{item.parents.artifactId}]; %#ok<AGROW>
    end
end
