function [proceed, suppress] = nhpulseConfirmStageLaunch(titleText, message)
% NHPULSECONFIRMSTAGELAUNCH Confirm a routine launch, optionally just once.
% Errors and stale-input checks are never suppressed by this dialog.
    proceed=false; suppress=false;
    fig=acsUiFigure('Name',titleText,'Position',[150 150 540 290], ...
        'Visible','off','WindowStyle','modal','Tag','nhpulseLaunchConfirmation', ...
        'CloseRequestFcn',@cancel);
    cleanup=onCleanup(@() deleteIfValid(fig));
    grid=uigridlayout(fig,[3 1]);
    grid.RowHeight={130,48,36}; grid.Scrollable='on';
    uitextarea(grid,'Editable','off','Value',splitlines(string([message newline newline ...
        'Downstream artifacts may become stale and will be marked accordingly.'])));
    checkbox=uicheckbox(grid,'Text', ...
        'Don''t show routine stage-launch confirmations again for this project.', ...
        'WordWrap','on','Tag','nhpulseSuppressLaunchConfirmation');
    buttons=uigridlayout(grid,[1 3]); buttons.ColumnWidth={'1x',100,100};
    buttons.Padding=[0 0 0 0];
    uilabel(buttons,'Text','');
    uibutton(buttons,'Text','Cancel','ButtonPushedFcn',@cancel);
    uibutton(buttons,'Text','Continue','ButtonPushedFcn',@accept);
    fig.Visible='on';
    uiwait(fig);
    function accept(~,~)
        proceed=true; suppress=checkbox.Value; uiresume(fig);
    end
    function cancel(~,~)
        uiresume(fig);
    end
end
function deleteIfValid(fig)
    if isgraphics(fig), delete(fig); end
end
