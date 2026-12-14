function report=nhpulseTestSubjectImportDialog(varargin)
% Check import dialog layout and cancel without selecting/writing subject data.
    p=inputParser; addParameter(p,'screenshotFile','',@(x) ischar(x)||isstring(x)); parse(p,varargin{:});
    failure=[]; visited=false;
    t=timer('ExecutionMode','fixedSpacing','Period',0.5,'TimerFcn',@visit);
    cleanup=onCleanup(@() stopTimer(t)); start(t);
    request=nhpulseImportSubjectDialog(tempdir);
    stop(t);
    if ~isempty(failure), rethrow(failure); end
    assert(visited && ~request.accepted,'Cancel did not return an unaccepted request.');
    report=struct('passed',true); fprintf('Real-subject import dialog layout/cancel self-test: PASS\n');
    function visit(~,~)
        figures=findall(groot,'Type','figure','Tag','nhpulseRealSubjectImport');
        if isempty(figures), return; end
        fig=figures(1);
        if ~strcmp(fig.Visible,'on') || ~strcmp(get(fig,'WaitStatus'),'waiting'), return; end
        try
            g=findall(fig,'Type','uigridlayout');
            assert(any(arrayfun(@(x) strcmp(x.Scrollable,'on'),g)));
            fields=findall(fig,'Type','uieditfield'); assert(numel(fields)==7);
            buttons=findall(fig,'Type','uibutton');
            cancel=buttons(strcmp({buttons.Text},'Cancel')); assert(isscalar(cancel));
            if ~isempty(p.Results.screenshotFile), exportapp(fig,char(p.Results.screenshotFile)); end
            visited=true; stop(t); cancel.ButtonPushedFcn(cancel,[]);
        catch err
            failure=err; stop(t); delete(fig);
        end
    end
end
function stopTimer(t)
    if isvalid(t), stop(t); delete(t); end
end
