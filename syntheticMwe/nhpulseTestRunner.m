function report=nhpulseTestRunner()
% Exercise aggregation, failures, reports, selection guards, and state cleanup.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    catalog=nhpulseRunTests('listOnly',true,'suite','all');
    assert(numel(unique({catalog.name}))==numel(catalog));
    assert(all(cellfun(@(x) ~isempty(which(x)),{catalog.name})));
    originalPath=path; originalFolder=pwd; originalRandom=rng;
    result=nhpulseRunTests('tests',{@pass,@fail,@falseFlag,@after}, ...
        'outputDir',root,'throwOnFailure',false);
    assert(~result.passed&&result.nPassed==2&&result.nFailed==2);
    assert(strcmp(result.suite,'selected'));
    assert(strcmp(result.results(2).identifier,'runnerFixture:Expected'));
    assert(strcmp(result.results(3).identifier,'nhpulseRunTests:ReportedFailure'));
    assert(contains(result.results(1).output,'fixture <output> & text'));
    assert(strcmp(path,originalPath)&&strcmp(pwd,originalFolder)&&isequal(rng,originalRandom));
    saved=jsondecode(fileread(fullfile(root,'results.json'))); assert(saved.nFailed==2);
    xml=xmlread(fullfile(root,'junit.xml'));
    assert(xml.getElementsByTagName('testcase').getLength()==4);
    assert(xml.getElementsByTagName('failure').getLength()==2);
    caught=false;
    try
        nhpulseRunTests('tests',{@fail},'outputDir',root);
    catch err
        caught=strcmp(err.identifier,'nhpulseRunTests:Failed');
    end
    assert(caught&&isfile(fullfile(root,'junit.xml')));
    reject(@() nhpulseRunTests('tests',{'notARegisteredTest'}),'nhpulseRunTests:UnknownTest');
    reject(@() nhpulseRunTests('suite','missing'),'MATLAB:unrecognizedStringChoice');
    report=struct('passed',true); disp('Consolidated test-runner self-test: PASS');
    function value=pass()
        fprintf('fixture <output> & text\n'); rng(100); cd(root);
        value=struct('passed',true);
    end
    function value=fail() %#ok<STOUT>
        cd(root); rng(200); error('runnerFixture:Expected','Expected <failure> & details.');
    end
    function value=falseFlag()
        value=struct('passed',false);
    end
    function value=after()
        assert(strcmp(pwd,originalFolder)&&isequal(rng,originalRandom));
        value=struct('passed',true);
    end
end
function reject(call,id)
    caught=false;
    try
        call();
    catch err
        assert(strcmp(err.identifier,id),'Unexpected error: %s',err.identifier);
        caught=true;
    end
    assert(caught,'Expected input rejection.');
end
