function report = nhpulseTestAppStartupAndFocus()
% NHPULSETESTAPPSTARTUPANDFOCUS Check root-only startup and retained tools.
    repoRoot=fileparts(fileparts(mfilename('fullpath')));
    originalPath=path;
    pathCleanup=onCleanup(@() path(originalPath));
    root=tempname; mkdir(root);
    cleanup=onCleanup(@() rmdir(root,'s'));
    restoredefaultpath; addpath(repoRoot);
    assert(exist('acsUiFigure','file')~=2);
    app=nhpulseApp(root,'visible','off','persistSession',false,'discoverLegacy','never');
    windowCleanup=onCleanup(@() closeIfValid(app.Figure));
    assert(isgraphics(app.Figure));
    assert(strcmpi(which('acsUiFigure'),fullfile(repoRoot,'acsUtilities','acsUiFigure.m')));
    assert(exist('makeEdgeRails','file')==2);
    setNHPulsePath('savePath',false,'verbose',false);
    app.Figure.Visible='on'; drawnow;
    baseline=findall(groot,'Type','figure');
    child=acsUiFigure('Name','Temporary tool','Visible','on');
    childCleanup=onCleanup(@() closeIfValid(child));
    nhpulseRestoreAppFocus(app.Figure,baseline);
    assert(isappdata(child,'nhpulseAppFocusListener'));
    delete(child);
    pause(0.4); drawnow;
    assert(isempty(timerfindall('Tag','nhpulseReturnAppFocus')));
    assert(isgraphics(app.Figure) && strcmp(app.Figure.Visible,'on'));
    nhpulseRestoreAppFocus(app.Figure,findall(groot,'Type','figure'));
    pause(0.4); drawnow;
    assert(isempty(timerfindall('Tag','nhpulseReturnAppFocus')));
    report=struct('passed',true);
    fprintf('Root-only app startup and tool-focus callback checks passed.\n');
end
function closeIfValid(fig)
    if isgraphics(fig), delete(fig); end
end
