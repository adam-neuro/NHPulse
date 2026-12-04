function fig = acsFigure(varargin)
% ACSFIGURE Create/select a MATLAB figure, fitting new windows at launch.
% Accepts the same inputs as figure; does not change global figure defaults.
    existing = findall(groot, 'Type', 'figure');
    fig = figure(varargin{:});
    if ~any(fig == existing)
        acsFitFigureToScreen(fig);
    end
end
