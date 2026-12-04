function report = nhpulseTestGuiAcceptance()
% NHPULSETESTGUIACCEPTANCE Verify visible confirmation without modal dialogs.
    fig = acsFigure('Visible','off','Name','Selection test');
    cleanup = onCleanup(@() delete(fig));
    button = uicontrol(fig,'Style','pushbutton','String','Accept target');
    acsConfirmGuiSelection(fig,'Target voxel accepted.');
    banner = findall(fig,'Tag','acsSelectionAcceptedBanner');
    assert(isscalar(banner) && strcmp(banner.String,'Target voxel accepted.'));
    assert(strcmp(button.Enable,'off') && strcmp(button.String,'Accepted'));
    assert(strcmp(fig.Name,'Selection test | Accepted'));
    acsConfirmGuiSelection(fig,'Updated acceptance message.');
    assert(numel(findall(fig,'Tag','acsSelectionAcceptedBanner'))==1);
    assert(strcmp(fig.Name,'Selection test | Accepted'));
    assert(strcmp(banner.String,'Updated acceptance message.'));
    report = struct('passed',true);
    fprintf('GUI acceptance feedback checks passed.\n');
end
