function fig = acsUiFigure(varargin)
% ACSUIFIGURE Create an application figure with shared display containment.
    fig = uifigure(varargin{:});
    acsFitFigureToScreen(fig);
end
