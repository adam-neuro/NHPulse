function control = acsScrollableText(parent, varargin)
% ACSSCROLLABLETEXT Read-only status/help list with native scrolling.
% Update dynamic content using acsSetScrollableText(control, text).
    control = uicontrol(parent, 'Style', 'listbox', ...
        'BackgroundColor', 'w', 'HorizontalAlignment', 'left', ...
        varargin{:});
    acsSetScrollableText(control, get(control, 'String'));
end
