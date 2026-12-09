function [ready,missing] = nhpulseLeadFieldProductsAvailable(value)
% A saved request report alone is not a completed lead field.
    missing={};
    if ~isstruct(value) || ~all(isfield(value,{'t1File','simulationTag'}))
        ready=false; missing={'lead-field subject/tag metadata'}; return;
    end
    [folder,stem]=fileparts(value.t1File);
    prefix=fullfile(folder,[stem '_' char(value.simulationTag)]);
    files={[prefix '_roastResult.mat'],[prefix '_roastOptions.mat'],[prefix '.mat']};
    for i=1:numel(files)
        if ~isfile(files{i}), missing{end+1}=files{i}; end %#ok<AGROW>
    end
    ready=isempty(missing);
end
