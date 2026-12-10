function [proceed, suppress] = nhpulseConfirmStageLaunch(titleText, message, varargin)
% NHPULSECONFIRMSTAGELAUNCH Confirm a routine launch, optionally just once.
% Errors and stale-input checks are never suppressed by this dialog.
    p=inputParser;
    addParameter(p,'consequence','Downstream artifacts may become stale and will be marked accordingly.',@(x) ischar(x)||isstring(x));
    addParameter(p,'suppressionText','Don''t show routine stage-launch confirmations again for this project.',@(x) ischar(x)||isstring(x));
    parse(p,varargin{:}); opts=p.Results;
    proceed=false; suppress=false; finished=false;
    fig=acsUiFigure('Name',titleText,'Position',[150 150 540 290], ...
        'Visible','off','WindowStyle','modal','Tag','nhpulseLaunchConfirmation', ...
        'CloseRequestFcn',@cancel);
    cleanup=onCleanup(@() deleteIfValid(fig));
    grid=uigridlayout(fig,[3 1]);
    grid.RowHeight={130,48,36}; grid.Scrollable='on';
    uitextarea(grid,'Editable','off','Value',splitlines(string([message newline newline ...
        char(opts.consequence)])));
    checkbox=uicheckbox(grid,'Text', ...
        char(opts.suppressionText), ...
        'WordWrap','on','Tag','nhpulseSuppressLaunchConfirmation');
    buttons=uigridlayout(grid,[1 3]); buttons.ColumnWidth={'1x',100,100};
    buttons.Padding=[0 0 0 0];
    uilabel(buttons,'Text','');
    uibutton(buttons,'Text','Cancel','ButtonPushedFcn',@cancel);
    uibutton(buttons,'Text','Continue','ButtonPushedFcn',@accept);
    fig.Visible='on';
    if ~finished && isgraphics(fig), uiwait(fig); end
    % Close explicitly: nested callbacks can retain this workspace and defer
    % onCleanup until long after the caller starts its next operation.
    deleteIfValid(fig);
    clear cleanup;
    drawnow;
    function accept(~,~)
        if finished, return; end
        proceed=true; suppress=checkbox.Value;
        finish();
    end
    function cancel(~,~)
        if finished, return; end
        finish();
    end
    function finish()
        finished=true;
        if isgraphics(fig)
            fig.Visible='off';
            delete(fig);
        end
    end
end
function deleteIfValid(fig)
    if isgraphics(fig), delete(fig); end
end
