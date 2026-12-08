function impact=nhpulseStageImpact(context, outputKeys)
% NHPULSESTAGEIMPACT Preview downstream dependencies without changing artifacts.
    manifest=nhpulseLoadManifest(context.manifestFile);
    artifacts=manifest.artifacts;
    seeds=false(1,numel(artifacts));
    for i=1:numel(artifacts)
        key=artifacts(i).artifactId;
        if isfield(artifacts(i).metadata,'artifactKey'), key=artifacts(i).metadata.artifactKey; end
        seeds(i)=any(strcmp(key,outputKeys)) || any(strcmp(artifacts(i).artifactId,outputKeys));
    end
    affected=seeds;
    changed=true;
    while changed
        prior=affected;
        ids={artifacts(affected).artifactId};
        for i=1:numel(artifacts)
            if any(ismember({artifacts(i).parents.artifactId},ids)), affected(i)=true; end
        end
        changed=~isequal(prior,affected);
    end
    impact=struct('outputIds',{{artifacts(seeds).artifactId}}, ...
        'dependentIds',{{artifacts(affected & ~seeds).artifactId}},'message','');
    if any(seeds)
        impact.message=sprintf('%d existing output(s) may be replaced; %d downstream artifact(s) may need rebuilding if their inputs change.', ...
            nnz(seeds),nnz(affected & ~seeds));
        labels={artifacts(affected & ~seeds).label};
        if ~isempty(labels)
            impact.message=[impact.message newline strjoin(labels(1:min(12,numel(labels))),newline)];
        end
    else
        impact.message='This stage has no existing registered outputs to replace in this run.';
    end
end
