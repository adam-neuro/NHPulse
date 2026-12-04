function acsSetScrollableText(control, content)
% ACSSETSCROLLABLETEXT Update all lines while retaining the scroll position.
    lines = cellstr(splitlines(join(string(content), newline)));
    if isempty(lines), lines = {''}; end
    top = min(max(1, get(control, 'ListboxTop')), numel(lines));
    set(control, 'Value', 1, 'String', lines, 'ListboxTop', top);
end
