function acsConfirmGuiSelection(fig, message)
% ACSCONFIRMGUISELECTION Show immediate acceptance feedback in a preview.
% This acknowledges selection acceptance, not completion of subsequent saves.
    if ~isscalar(fig) || ~isgraphics(fig, 'figure'), return; end
    tag = 'acsSelectionAcceptedBanner';
    banner = findall(fig, 'Type', 'uicontrol', 'Tag', tag);
    if isempty(banner)
        banner = uicontrol(fig, 'Style', 'text', 'Units', 'normalized', ...
            'Position', [0.01 0.945 0.98 0.05], 'Tag', tag, ...
            'BackgroundColor', [0.85 0.96 0.86], ...
            'ForegroundColor', [0.08 0.30 0.12], ...
            'FontWeight', 'bold', 'FontSize', 10, ...
            'HorizontalAlignment', 'center');
    end
    set(banner, 'String', char(message));
    if ~isappdata(fig, 'acsSelectionOriginalTitle')
        setappdata(fig, 'acsSelectionOriginalTitle', get(fig, 'Name'));
    end
    set(fig, 'Name', [getappdata(fig, 'acsSelectionOriginalTitle') ' | Accepted']);
    buttons = findall(fig, 'Type', 'uicontrol', 'Style', 'pushbutton');
    for i = 1:numel(buttons)
        label = strtrim(get(buttons(i), 'String'));
        if ischar(label) && ~isempty(regexpi(label, '^(done|accept)(\s|$)', 'once'))
            set(buttons(i), 'String', 'Accepted', 'Enable', 'off');
        end
    end
    drawnow nocallbacks;
end
