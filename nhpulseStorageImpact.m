function impact=nhpulseStorageImpact(audit,selection)
% NHPULSESTORAGEIMPACT Read-only dependency/reference footprint of a selection.
% "Unshared" is scoped to the audit and is never a deletion recommendation.
    validateattributes(selection,{'numeric'},{'vector','integer','positive'});
    selection=unique(selection(:)');
    if any(selection>numel(audit.artifacts)), error('nhpulseStorageImpact:BadSelection','Unknown artifact index.'); end
    upstream=walk(selection,'parents');
    affected=selection;
    % Changing a shared file also affects other indexed references to that file.
    for a=selection
        affected=union(affected,audit.files(audit.artifacts(a).fileIndex).artifactIndices);
    end
    downstream=walk(affected,'children'); downstream=setdiff(union(affected,downstream),selection);
    footprint=union(selection,walk(selection,'children'));
    retention=struct('path',{},'reason',{},'fileIndex',{});
    for f=1:numel(audit.files)
        file=audit.files(f); references=file.artifactIndices;
        if ~any(ismember(references,footprint)), continue; end
        reason='Unshared within selection; ownership not established';
        if any(~ismember(references,footprint))
            reason='Retain: referenced outside the selected dependency branch';
        elseif strcmp(file.relationship,'Referenced input') || ...
                any(ismember({audit.artifacts(references).type},{'nhpulse.anatomy','nhpulse.segmentation'}))
            reason='Retain: source anatomy, segmentation, or input reference';
        elseif strcmp(file.location,'External')
            reason='Retain: external reference; ownership unknown';
        end
        retention(end+1)=struct('path',file.path,'reason',reason,'fileIndex',f); %#ok<AGROW>
    end
    impact=struct('selection',selection,'upstream',setdiff(upstream,selection), ...
        'downstream',downstream,'referenceFootprint',retention, ...
        'notice','Preview only. No deletion safety is established; other projects may reference these files.');
    function found=walk(start,direction)
        found=[]; queue=start;
        while ~isempty(queue)
            index=queue(1); queue(1)=[];
            next=audit.artifacts(index).(direction);
            next=setdiff(next,union(found,start)); found=union(found,next); queue=union(queue,next);
        end
    end
end
