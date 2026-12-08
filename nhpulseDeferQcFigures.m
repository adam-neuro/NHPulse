function cleanup = nhpulseDeferQcFigures()
% NHPULSEDEFERQCFIGURES Hide opted-in QC windows until app collection ends.
% Clear the returned guard AFTER collecting Results. Uncollected QC windows
% are made visible on cleanup, including after errors or cancellation.
    key='nhpulseDeferredQcContext';
    previous=getappdata(groot,key);
    [~,token]=fileparts(tempname);
    setappdata(groot,key,struct('token',token));
    cleanup=onCleanup(@() restoreContext(key,previous,token));
end

function restoreContext(key,previous,token)
    current=getappdata(groot,key);
    if isstruct(current) && isfield(current,'token') && strcmp(current.token,token)
        if isempty(previous), rmappdata(groot,key);
        else, setappdata(groot,key,previous); end
    end
    figures=findall(groot,'Type','figure');
    for i=1:numel(figures)
        fig=figures(i);
        if isappdata(fig,'nhpulseDeferredQcToken') && ...
                strcmp(getappdata(fig,'nhpulseDeferredQcToken'),token)
            rmappdata(fig,'nhpulseDeferredQcToken');
            fig.Visible='on';
        end
    end
end
