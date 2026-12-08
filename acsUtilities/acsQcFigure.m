function fig = acsQcFigure(varargin)
% ACSQCFIGURE Create a QC figure, deferring display during app collection.
% Ordinary command-line calls behave like acsFigure. Selection tools should
% continue to use acsFigure/acsUiFigure rather than this QC-only factory.
    context=getappdata(groot,'nhpulseDeferredQcContext');
    requested=get(groot,'DefaultFigureVisible');
    visibleIndex=[];
    for i=1:2:numel(varargin)-1
        if (ischar(varargin{i}) || isstring(varargin{i})) && strcmpi(varargin{i},'Visible')
            requested=varargin{i+1}; visibleIndex=i+1;
        end
    end
    deferred=isstruct(context) && isfield(context,'token') && strcmpi(requested,'on');
    if deferred
        if isempty(visibleIndex), varargin=[varargin,{'Visible','off'}];
        else, varargin{visibleIndex}='off'; end
    end
    fig=acsFigure(varargin{:});
    setappdata(fig,'nhpulseFigureRole','qc');
    if deferred, setappdata(fig,'nhpulseDeferredQcToken',context.token); end
end
