function report=nhpulseTestDataReportLoading()
% Legacy data is readable; suppression is deliberately no longer attempted.
    root=tempname; mkdir(root); folderCleanup=onCleanup(@() rmdir(root,'s'));
    originalFigures=findall(groot,'Type','figure');
    figureCleanup=onCleanup(@() closeNewFigures(originalFigures));
    initialStyle=get(groot,'DefaultFigureWindowStyle');
    styleCleanup=onCleanup(@() set(groot,'DefaultFigureWindowStyle',initialStyle));
    fig=acsFigure('Visible','on','Name','Legacy saved layout'); plot(1:4);
    windowCleanup=onCleanup(@() deleteIfValid(fig));
    out=struct('figure',fig,'nested',{{fig,0}},'names',{{'custom1'}},'coordinates',[1 2 3]);
    file=fullfile(root,'legacy.mat'); save(file,'out');
    baseline=findall(groot,'Type','figure'); defaultVisible=get(groot,'DefaultFigureVisible');
    loaded=acsLoadDataReport(file);
    assert(isempty(loaded.out.figure) && isempty(loaded.out.nested{1}));
    assert(loaded.out.nested{2}==0 && isequal(loaded.out.coordinates,[1 2 3]));
    assert(isequal(get(groot,'DefaultFigureVisible'),defaultVisible));
    assert(strcmp(fig.Visible,'on'),'The original user window was changed.');
    % The real-world case has a closed source figure and v7.3 reports, often
    % repeated under multiple saved variables and table metadata.
    legacy=acsFigure('Visible','on','Name','ROAST capMaker custom layout QC');
    legacy.WindowStyle='docked';
    out.figure=legacy; out.nested={legacy,0};
    out.table=table(1); out.table.Properties.UserData=legacy;
    outToSave=out; qcFigure=legacy;
    newer=fullfile(root,'legacy-v73.mat'); save(newer,'out','outToSave','qcFigure','-v7.3');
    delete(legacy);
    set(groot,'DefaultFigureWindowStyle','docked');
    loaded=acsLoadDataReport(newer);
    drawnow; pause(0.05); drawnow;
    assert(isempty(loaded.out.figure)&&isempty(loaded.out.table.Properties.UserData));
    assert(isempty(loaded.outToSave.nested{1}));
    assert(isequal(get(groot,'DefaultFigureVisible'),defaultVisible));
    assert(strcmp(get(groot,'DefaultFigureWindowStyle'),'docked'));
    assert(strcmp(fig.Visible,'on'),'Loading a docked report changed an existing user window.');
    report=struct('passed',true);
    disp('Fast legacy report loading and unchanged root-default checks passed (legacy figure replay is allowed).');
end
function closeNewFigures(before)
    figures=findall(groot,'Type','figure'); delete(figures(~ismember(figures,before)));
end
function deleteIfValid(fig)
    if isgraphics(fig), delete(fig); end
end
