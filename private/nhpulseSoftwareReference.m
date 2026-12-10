function shared=nhpulseSoftwareReference(path,field)
% Separate software dependencies from subject data without searching folders.
    shared=~isempty(regexpi(field, ...
        '^(nhpulseRoot|roastRoot|roastPath|spmPath|iso2meshPath|cvxPath|niftiPath|gmshPath|getdpPath|.*inpolyhedron.*|.*Executable)$','once'));
    if shared||isempty(path), return; end
    portable=strrep(char(path),'\','/'); [parent,name,extension]=fileparts(portable);
    if strcmpi(name,'inpolyhedron')&&strcmpi(extension,'.m'), shared=true; return; end
    code=any(strcmpi(extension,{'.m','.p','.exe'}))||startsWith(lower(extension),'.mex');
    if ~code, return; end
    repo=fileparts(fileparts(mfilename('fullpath')));
    try
        roots={'acsUtilities','capMaker','private','syntheticMwe','lib'};
        shared=nhpulseStorageInternal('same',parent,repo)|| ...
            any(cellfun(@(root) nhpulseStorageInternal('inside',path,fullfile(repo,root)),roots));
    catch
        shared=false;
    end
end
