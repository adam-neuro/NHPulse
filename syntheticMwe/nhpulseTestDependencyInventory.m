function report=nhpulseTestDependencyInventory()
% Verify the default report does not execute SPM, solvers, or global ver.
    root=tempname; mkdir(root);
    previousPath=path;
    previousExecutablePath=getenv('PATH');
    cleanup=onCleanup(@() restore(previousPath,previousExecutablePath,root));
    writeStub(root,'ver',sprintf([ ...
        'function out=ver(name)\n' ...
        'if nargin==0, error(''inventoryTest:GlobalVer'',''Do not scan every library.''); end\n' ...
        'switch lower(name)\ncase ''matlab'', label=''MATLAB'';\n' ...
        'case ''images'', label=''Image Processing Toolbox'';\n' ...
        'case ''stats'', label=''Statistics and Machine Learning Toolbox'';\n' ...
        'otherwise, error(''inventoryTest:Product'',''Unexpected product.''); end\n' ...
        'out=struct(''Name'',label,''Version'',''test'',''Release'','''',''Date'','''');\nend\n']));
    writeStub(root,'system',sprintf([ ...
        'function varargout=system(varargin)\n' ...
        'error(''inventoryTest:Subprocess'',''Dependency inventory must not execute programs.'');\nend\n']));
    names={'spm_vol','spm_read_vols','spm_write_vol','spm_type'};
    for i=1:numel(names)
        writeStub(root,names{i},sprintf([ ...
            'function varargout=%s(varargin)\n' ...
            'error(''inventoryTest:NativeProbe'',''Explicit SPM probe reached the sentinel.'');\nend\n'],names{i}));
    end
    mkdir(fullfile(root,'@file_array')); mkdir(fullfile(root,'@file_array','private'));
    touch(fullfile(root,['spm_slice_vol.' mexext]));
    touch(fullfile(root,'@file_array','private',['file2mat.' mexext]));
    touch(fullfile(root,'@file_array','private',['mat2file.' mexext]));
    binaryNames={'getdp','gmsh'};
    for i=1:numel(binaryNames)
        name=binaryNames{i}; if ispc, name=[name '.exe']; end
        file=fullfile(root,name); touch(file);
        if isunix, java.io.File(file).setExecutable(true); end
    end
    setenv('PATH',[root pathsep previousExecutablePath]);
    addpath(root,'-begin');
    inventory=nhpulseCheckDependencies('verbose',false);
    assert(~inventory.spm.ioProbed && inventory.spm.readAvailable && inventory.spm.writeAvailable);
    assert(~inventory.spm.readWorks && ~inventory.spm.writeWorks);
    assert(~inventory.executablesExecuted && numel(inventory.products)==3);
    assert(inventory.core(strcmp({inventory.core.name},'GetDP')).available);
    assert(inventory.core(strcmp({inventory.core.name},'Gmsh')).available);
    assert(contains(inventory.spm.notes,'NOT been tested'));
    output=evalc('nhpulseCheckDependencies();');
    assert(contains(output,'Checking:') && contains(output,'Inventory completed'));
    delete(fullfile(root,'@file_array','private',['mat2file.' mexext]));
    missing=nhpulseCheckDependencies('verbose',false);
    assert(~missing.spm.writeAvailable && ~missing.fullWorkflowLikely);
    assert(numel(missing.spm.missingWriteBinaries)==1);
    probe=nhpulseCheckDependencies('verbose',false,'probeSpmIo',true);
    assert(probe.spm.ioProbed && ~probe.spm.readWorks && ~probe.spm.writeWorks);
    assert(contains(probe.spm.readError,'sentinel') && contains(probe.spm.writeError,'sentinel'));
    report=struct('passed',true);
    fprintf('Dependency inventory safety, progress, and opt-in probe checks passed.\n');
end
function writeStub(folder,name,text)
    fid=fopen(fullfile(folder,[name '.m']),'w'); guard=onCleanup(@() fclose(fid));
    fprintf(fid,'%s',text);
end
function touch(file)
    fid=fopen(file,'w'); fprintf(fid,'not a real binary'); fclose(fid);
end
function restore(previousPath,previousExecutablePath,root)
    path(previousPath);
    setenv('PATH',previousExecutablePath);
    if isfolder(root), rmdir(root,'s'); end
end
