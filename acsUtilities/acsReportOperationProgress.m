function acsReportOperationProgress(message, fraction)
% ACSREPORTOPERATIONPROGRESS Report an app phase; no-op for standalone use.
% fraction, when supplied, describes this phase only, not an overall ETA.
    if nargin<2, fraction=NaN; end
    sink=getappdata(groot,'nhpulseOperationSink');
    if isstruct(sink) && isfield(sink,'report')
        sink.report(char(message),fraction);
    end
end
