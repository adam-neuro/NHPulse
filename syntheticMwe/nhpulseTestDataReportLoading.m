function report=nhpulseTestDataReportLoading()
% Legacy serialized plots must not create duplicate windows during data loads.
    root=tempname; mkdir(root); folderCleanup=onCleanup(@() rmdir(root,'s'));
    fig=acsFigure('Visible','on','Name','Legacy saved layout'); plot(1:4);
    windowCleanup=onCleanup(@() deleteIfValid(fig));
    out=struct('figure',fig,'nested',{{fig,0}},'names',{{'custom1'}},'coordinates',[1 2 3]);
    file=fullfile(root,'legacy.mat'); save(file,'out');
    baseline=findall(groot,'Type','figure'); defaultVisible=get(groot,'DefaultFigureVisible');
    loaded=acsLoadDataReport(file);
    assert(isempty(loaded.out.figure) && isempty(loaded.out.nested{1}));
    assert(loaded.out.nested{2}==0 && isequal(loaded.out.coordinates,[1 2 3]));
    assert(isequal(sort(findall(groot,'Type','figure')),sort(baseline)));
    assert(isequal(get(groot,'DefaultFigureVisible'),defaultVisible));
    assert(strcmp(fig.Visible,'on'),'The original user window was changed.');
    report=struct('passed',true);
    disp('Legacy report data-only loading and figure isolation checks passed.');
end
function deleteIfValid(fig)
    if isgraphics(fig), delete(fig); end
end
