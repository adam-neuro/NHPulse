function report = nhpulseTestScrollableText()
% NHPULSETESTSCROLLABLETEXT Check multiline updates and scroll retention.
    fig = acsFigure('Visible', 'off');
    cleanup = onCleanup(@() delete(fig));
    lines = compose('Status line %d', (1:80)');
    control = acsScrollableText(fig, 'Units', 'normalized', ...
        'Position', [0.1 0.1 0.8 0.2], 'String', lines);
    assert(strcmp(control.Style, 'listbox'));
    assert(numel(control.String)==80);
    control.ListboxTop = 25;
    acsSetScrollableText(control, strjoin(lines, newline));
    assert(numel(control.String)==80 && control.ListboxTop==25);
    fig.Position(3:4) = [400 300];
    acsSetScrollableText(control, {'one'; 'two'});
    assert(numel(control.String)==2 && control.ListboxTop<=2);
    acsSetScrollableText(control, '');
    assert(numel(control.String)==1);
    report = struct('passed',true);
    fprintf('Scrollable text checks passed.\n');
end
