function data=acsLoadDataReport(file,varargin)
% ACSLOADDATAREPORT Read trusted report data and discard returned UI handles.
% No figure listeners, root-default changes, or event-queue flushes are used.
% Old reports containing serialized figures may open them during MATLAB LOAD.
% New reports must use acsDataOnlyReport before saving to avoid that side effect.
    data=acsDataOnlyReport(load(file,varargin{:}));
end
