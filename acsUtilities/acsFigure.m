function fig = acsFigure(varargin)
% ACSFIGURE Create/select a MATLAB figure and keep its window on screen.
% Accepts the same inputs as figure; does not change global figure defaults.
    fig = figure(varargin{:});
    acsFitFigureToScreen(fig);
end
