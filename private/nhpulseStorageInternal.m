function varargout=nhpulseStorageInternal(action,varargin)
% Shared path, streaming-checksum, and metadata operations for storage tools.
    switch action
        case 'canonical', varargout{1}=canonical(varargin{1});
        case 'inside', varargout{1}=inside(varargin{1},varargin{2});
        case 'relative'
            file=canonical(varargin{1}); root=canonical(varargin{2});
            if ~inside(file,root)||same(file,root), error('nhpulseStorage:OutsideRoot','Expected a file inside %s.',root); end
            varargout{1}=strrep(file(numel(root)+2:end),filesep,'/');
        case 'same', varargout{1}=same(canonical(varargin{1}),canonical(varargin{2}));
        case 'assertProject'
            folder=canonical(varargin{1});
            while ~isempty(folder)
                [parent,name]=fileparts(folder);
                if ~isempty(regexpi(name,'\.partial-[0-9a-f]{8}$','once'))||isfile(fullfile(folder,'nhpulse-backup.json'))|| ...
                        isfile(fullfile(folder,'nhpulse-quarantine.json'))||isfile(fullfile(folder,'nhpulse-quarantine-entry.json'))
                    error('nhpulseStorage:NotWorkingProject','Archives and incomplete copies cannot be opened as working projects. Select the original or a completed project duplicate.');
                end
                record=fullfile(folder,'.nhpulse','duplication.json');
                if isfile(record)
                    data=jsondecode(fileread(record));
                    if ~isfield(data,'status')||~strcmp(data.status,'verified')
                        error('nhpulseStorage:NotWorkingProject','This project copy was not completed.');
                    end
                end
                if strcmp(parent,folder), break; end
                folder=parent;
            end
        case 'hash'
            varargout{1}=hashFile(varargin{:});
        case 'copy'
            varargout{1}=copyFile(varargin{:});
        case 'textHash'
            digest=java.security.MessageDigest.getInstance('SHA-256');
            digest.update(unicode2native(char(varargin{1}),'UTF-8')); varargout{1}=hex(digest);
        case 'bytesHash'
            digest=java.security.MessageDigest.getInstance('SHA-256');
            digest.update(uint8(varargin{1})); varargout{1}=hex(digest);
        case 'writeJson'
            file=varargin{1}; value=varargin{2}; folder=fileparts(file);
            temporary=[tempname(folder) '.json']; cleanup=onCleanup(@() removeFile(temporary));
            fid=fopen(temporary,'w','n','UTF-8');
            if fid<0, error('nhpulseStorage:WriteFailed','Could not write metadata in %s.',folder); end
            close=onCleanup(@() fclose(fid));
            count=fprintf(fid,'%s\n',jsonencode(value,'PrettyPrint',true));
            if count<0, error('nhpulseStorage:WriteFailed','Metadata write failed.'); end
            clear close;
            [ok,message]=movefile(temporary,file,'f');
            if ~ok, error('nhpulseStorage:WriteFailed','%s',message); end
        case 'moveNew'
            empty=javaArray('java.nio.file.CopyOption',0);
            java.nio.file.Files.move(java.io.File(varargin{1}).toPath(),java.io.File(varargin{2}).toPath(),empty);
        otherwise, error('nhpulseStorage:UnknownAction','Unknown storage operation.');
    end
end
function value=copyFile(source,target,progress)
    input=fopen(source,'rb');
    if input<0, error('nhpulseStorage:ReadFailed','Cannot read %s.',source); end
    closeInput=onCleanup(@() fclose(input)); output=fopen(target,'wb');
    if output<0, error('nhpulseStorage:WriteFailed','Cannot write %s.',target); end
    closeOutput=onCleanup(@() fclose(output)); digest=java.security.MessageDigest.getInstance('SHA-256'); done=0;
    while true
        bytes=fread(input,4*1024^2,'*uint8'); if isempty(bytes), break; end
        if fwrite(output,bytes,'uint8')~=numel(bytes), error('nhpulseStorage:WriteFailed','Incomplete write: %s',target); end
        digest.update(bytes); done=done+numel(bytes);
        if ~isempty(progress), progress(done); end
    end
    [message,code]=ferror(input); if code&&~feof(input), error('nhpulseStorage:ReadFailed','%s',message); end
    [message,code]=ferror(output); if code, error('nhpulseStorage:WriteFailed','%s',message); end
    value=hex(digest);
end
function path=canonical(path)
    path=char(path);
    if isempty(path), error('nhpulseStorage:EmptyPath','A nonempty path is required.'); end
    if isempty(regexp(path,'^([A-Za-z]:[\\/]|[\\/])','once')), path=fullfile(pwd,path); end
    path=char(java.io.File(path).getCanonicalPath());
    % Resolve existing ancestors too, so destination checks follow junctions.
    ancestor=path; tail={};
    while ~isfolder(ancestor)&&~isfile(ancestor)
        [parent,name,ext]=fileparts(ancestor);
        if strcmp(parent,ancestor)||isempty(parent), break; end
        tail=[{[name ext]} tail]; ancestor=parent; %#ok<AGROW>
    end
    try
        ancestor=char(java.io.File(ancestor).toPath().toRealPath(javaArray('java.nio.file.LinkOption',0)).toString());
        path=fullfile(ancestor,tail{:});
    catch
        % File.getCanonicalPath still supplies a normalized absolute path.
    end
end
function tf=inside(path,root)
    path=canonical(path); root=canonical(root);
    if ispc, path=lower(path); root=lower(root); end
    prefix=root; if ~endsWith(prefix,filesep), prefix=[prefix filesep]; end
    tf=strcmp(path,root)||startsWith(path,prefix);
end
function tf=same(a,b)
    if ispc, tf=strcmpi(a,b); else, tf=strcmp(a,b); end
end
function value=hashFile(file,progress)
    if nargin<2, progress=[]; end
    meta=dir(file);
    if ~isscalar(meta)||meta.isdir, error('nhpulseStorage:ReadFailed','Expected one existing file: %s',file); end
    fid=fopen(file,'rb');
    if fid<0, error('nhpulseStorage:ReadFailed','Cannot read %s.',file); end
    cleanup=onCleanup(@() fclose(fid)); digest=java.security.MessageDigest.getInstance('SHA-256'); total=0;
    while true
        chunk=fread(fid,4*1024^2,'*uint8'); if isempty(chunk), break; end
        digest.update(chunk); total=total+numel(chunk);
        if ~isempty(progress), progress(total); end
    end
    [message,code]=ferror(fid);
    if (code&&~feof(fid))||total~=meta.bytes, error('nhpulseStorage:ReadFailed','%s: %s',file,message); end
    value=hex(digest);
end
function value=hex(digest)
    value=lower(reshape(dec2hex(typecast(digest.digest(),'uint8'),2).',1,[]));
end
function removeFile(file)
    if isfile(file), delete(file); end
end
