function report=nhpulseRunTests(varargin)
% NHPULSERUNTESTS Run the registered NHPulse regression checks.
% report=nhpulseRunTests() runs the dependency-light, non-GUI fast suite.
% Options: suite ('fast','graphics','integration','all'), tests (names or
% function handles, overriding suite selection), listOnly, outputDir,
% throwOnFailure (default true). Missing prerequisites fail, never skip.
% Reports contain timings/errors, not scientific validation certificates.
    p=inputParser;
    addParameter(p,'suite','fast',@isText);
    addParameter(p,'tests',{},@(x) iscell(x)||isstring(x)||ischar(x));
    addParameter(p,'listOnly',false,@isBool);
    addParameter(p,'outputDir','',@isText);
    addParameter(p,'throwOnFailure',true,@isBool);
    parse(p,varargin{:}); opts=p.Results;
    suite=validatestring(char(opts.suite),{'fast','graphics','integration','all'});
    before=path; folder=pwd; random=rng;
    cleanup=onCleanup(@() restore(before,folder,random));
    repo=fileparts(mfilename('fullpath'));
    setNHPulsePath('repoRoot',repo,'includeExternal',false,'savePath',false,'verbose',false);
    catalog=nhpulseTestCatalog();
    selected=catalog(strcmp({catalog.suite},suite)|strcmp(suite,'all'));
    requested=opts.tests;
    if ischar(requested)||isstring(requested), requested=cellstr(requested); end
    if ~isempty(requested)
        selected=catalog([]);
        for i=1:numel(requested)
            value=requested{i};
            if isa(value,'function_handle')
                entry=struct('name',func2str(value),'suite','custom','arguments',{{}}, ...
                    'requiredFunctions',{{}},'call',value);
            else
                index=find(strcmp({catalog.name},char(value)),1);
                if isempty(index), error('nhpulseRunTests:UnknownTest','Unknown test: %s. Use listOnly=true.',char(value)); end
                entry=catalog(index);
            end
            selected(end+1)=entry; %#ok<AGROW>
        end
        suite='selected';
    end
    if isempty(selected), error('nhpulseRunTests:EmptySuite','No tests selected.'); end
    if opts.listOnly
        report=rmfield(selected,'call');
        for i=1:numel(report), fprintf('%-14s %s\n',report(i).suite,report(i).name); end
        return;
    end
    outputDir=char(opts.outputDir);
    if ~isempty(outputDir)
        outputDir=absolute(outputDir);
        if isfile(outputDir), error('nhpulseRunTests:BadOutput','outputDir names a file: %s',outputDir); end
        if ~isfolder(outputDir), mkdir(outputDir); end
    end
    template=struct('name','','suite','','status','','durationSeconds',0, ...
        'identifier','','message','','errorReport','','output','');
    results=repmat(template,numel(selected),1); started=tic;
    fprintf('NHPulse %s test suite: %d checks\n',suite,numel(selected));
    for i=1:numel(selected)
        entry=selected(i); current=template; current.name=entry.name; current.suite=entry.suite;
        fprintf('[%d/%d] %s ...\n',i,numel(selected),entry.name);
        testPath=path; testFolder=pwd; testRandom=rng;
        guard=onCleanup(@() restore(testPath,testFolder,testRandom));
        clock=tic;
        current.output=evalc('failure=invoke(entry);');
        current.durationSeconds=toc(clock);
        clear guard;
        if isempty(failure)
            current.status='passed';
        else
            current.status='failed'; current.identifier=failure.identifier;
            current.message=failure.message;
            current.errorReport=getReport(failure,'extended','hyperlinks','off');
        end
        results(i)=current;
        fprintf('  %s (%.2f s)\n',upper(current.status),current.durationSeconds);
        if ~isempty(failure), fprintf('%s\n',current.errorReport); end
        if ~isempty(outputDir)
            writeText(fullfile(outputDir,sprintf('%03d.log',i)),[current.output newline current.errorReport]);
        end
    end
    report=struct('schema','nhpulse.testReport','schemaVersion',1, ...
        'suite',suite,'createdOn',char(datetime('now','TimeZone','UTC')), ...
        'matlabVersion',version,'platform',computer,'durationSeconds',toc(started), ...
        'nPassed',nnz(strcmp({results.status},'passed')), ...
        'nFailed',nnz(strcmp({results.status},'failed')),'results',results);
    report.passed=report.nFailed==0;
    if ~isempty(outputDir)
        writeText(fullfile(outputDir,'results.json'),jsonencode(report,'PrettyPrint',true));
        writeJUnit(fullfile(outputDir,'junit.xml'),report);
    end
    fprintf('NHPulse tests: %d passed, %d failed (%.1f s).\n', ...
        report.nPassed,report.nFailed,report.durationSeconds);
    if ~report.passed && opts.throwOnFailure
        error('nhpulseRunTests:Failed','%d of %d tests failed. See the summary and optional outputDir reports.', ...
            report.nFailed,numel(results));
    end
    clear cleanup;
end

function failure=invoke(entry)
    failure=[];
    try
        for i=1:numel(entry.requiredFunctions)
            name=entry.requiredFunctions{i};
            if isempty(which(name))
                error('nhpulseRunTests:MissingDependency', ...
                    '%s requires %s. Configure dependencies or choose the fast suite.',entry.name,name);
            end
        end
        if nargout(entry.call)==0
            entry.call(entry.arguments{:});
        else
            value=entry.call(entry.arguments{:});
            if isstruct(value)&&isfield(value,'passed')
                if ~isBool(value.passed)||~value.passed
                    error('nhpulseRunTests:ReportedFailure','%s returned passed=false or an invalid passed flag.',entry.name);
                end
            end
        end
    catch err
        failure=err;
    end
end
function restore(previous,folder,random)
    cd(folder); path(previous); rng(random);
end
function value=absolute(value)
    if isempty(regexp(value,'^([A-Za-z]:[\\/]|[\\/])','once')), value=fullfile(pwd,value); end
    value=char(java.io.File(value).getCanonicalPath());
end
function writeText(file,value)
    fid=fopen(file,'w','n','UTF-8');
    if fid<0, error('nhpulseRunTests:CannotWrite','Cannot write test report: %s',file); end
    cleanup=onCleanup(@() fclose(fid)); fprintf(fid,'%s\n',value);
end
function writeJUnit(file,report)
    doc=com.mathworks.xml.XMLUtils.createDocument('testsuite');
    root=doc.getDocumentElement();
    root.setAttribute('name',['NHPulse ' report.suite]);
    root.setAttribute('tests',num2str(numel(report.results)));
    root.setAttribute('failures',num2str(report.nFailed));
    root.setAttribute('time',sprintf('%.6f',report.durationSeconds));
    for i=1:numel(report.results)
        row=report.results(i); item=doc.createElement('testcase');
        item.setAttribute('name',row.name); item.setAttribute('classname',['NHPulse.' row.suite]);
        item.setAttribute('time',sprintf('%.6f',row.durationSeconds));
        if strcmp(row.status,'failed')
            failure=doc.createElement('failure'); failure.setAttribute('message',row.message);
            failure.setAttribute('type',row.identifier);
            failure.appendChild(doc.createTextNode(row.errorReport)); item.appendChild(failure);
        end
        output=doc.createElement('system-out'); output.appendChild(doc.createTextNode(row.output));
        item.appendChild(output); root.appendChild(item);
    end
    xmlwrite(file,doc);
end
function tf=isText(value), tf=ischar(value)||(isstring(value)&&isscalar(value)); end
function tf=isBool(value), tf=islogical(value)&&isscalar(value); end
