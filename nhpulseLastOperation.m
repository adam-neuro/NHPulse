function record=nhpulseLastOperation(context)
% NHPULSELASTOPERATION Read the newest journal for this explicit run only.
    record=[];
    folder=fullfile(context.projectRoot,'.nhpulse','operations',context.runId);
    files=dir(fullfile(folder,'*.mat'));
    if isempty(files), return; end
    [~,order]=sort([files.datenum],'descend');
    for i=order
        file=fullfile(folder,files(i).name);
        try
            value=load(file,'record');
            if isfield(value,'record') && strcmp(value.record.schema,'nhpulse.operation')
                record=value.record; record.journalFile=file; return;
            end
        catch
            % A partially written or unreadable journal is not scientific input.
        end
    end
end
