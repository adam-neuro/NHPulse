function varargout=nhpulseCleanupInternal(action,varargin)
% Shared validation/journaling for explicit quarantine lifecycle operations.
    switch action
        case 'signature'
            value=varargin{1};
            for field={'signature','createdOn','requestedIndices','selectedIndices','addedDependents'}
                if isfield(value,field{1}), value=rmfield(value,field{1}); end
            end
            varargout{1}=nhpulseStorageInternal('textHash',jsonencode(value));
        case 'projectRoot'
            root=canonical(varargin{1}); repo=fileparts(fileparts(mfilename('fullpath')));
            if ~isfolder(root)||same(root,fileparts(root))||inside(repo,root)|| ...
                    isfolder(fullfile(root,'.git'))||isfile(fullfile(root,'setNHPulsePath.m'))
                error('nhpulseCleanup:UnsafeRoot','Select a data project, not a filesystem root or software repository: %s',root);
            end
            nhpulseStorageInternal('assertProject',root);
        case 'projectRootForRestore'
            root=canonical(varargin{1}); repo=fileparts(fileparts(mfilename('fullpath')));
            if ~same(root,char(varargin{1}))||same(root,fileparts(root))||inside(repo,root)||isfolder(fullfile(root,'.git'))
                error('nhpulseCleanup:UnsafeRoot','Receipt names a protected root: %s',root);
            end
        case 'quarantineRoot'
            root=canonical(varargin{1}); roots=varargin{2};
            if isfile(root), error('nhpulseCleanup:UnsafeQuarantine','Quarantine path is an existing file.'); end
            for k=1:numel(roots)
                if inside(root,roots{k})||inside(roots{k},root)
                    error('nhpulseCleanup:UnsafeQuarantine','Quarantine must be outside, and not an ancestor of, every indexed root.');
                end
            end
            if isfolder(root)&&~isfile(fullfile(root,'nhpulse-quarantine.json'))
                error('nhpulseCleanup:UnsafeQuarantine','Existing quarantine directory lacks its NHPulse library marker. Choose a new folder.');
            end
        case 'defaultQuarantineRoot'
            roots=cellfun(@canonical,cellstr(varargin{1}),'UniformOutput',false);
            preferred=''; if numel(varargin)>1, preferred=char(varargin{2}); end
            if ~isempty(preferred)
                try
                    nhpulseCleanupInternal('quarantineRoot',preferred,roots);
                    varargout{1}=canonical(preferred); return;
                catch err
                    if ~strcmp(err.identifier,'nhpulseCleanup:UnsafeQuarantine'), rethrow(err); end
                end
            end
            parent=fileparts(roots{1});
            while true
                candidate=fullfile(parent,'.nhpulse-quarantine');
                overlaps=any(cellfun(@(root) inside(candidate,root)||inside(root,candidate),roots));
                if ~overlaps, break; end
                next=fileparts(parent);
                if same(next,parent)
                    error('nhpulseCleanup:UnsafeQuarantine', ...
                        'Cannot choose quarantine outside these indexed roots. Index narrower data folders rather than a whole filesystem.');
                end
                parent=next;
            end
            for suffix=1:1000
                candidate=fullfile(parent,'.nhpulse-quarantine');
                if suffix>1, candidate=[candidate '-' num2str(suffix)]; end
                if ~isfile(candidate)&&(~isfolder(candidate)||isfile(fullfile(candidate,'nhpulse-quarantine.json')))
                    nhpulseCleanupInternal('quarantineRoot',candidate,roots);
                    varargout{1}=canonical(candidate); return;
                end
            end
            error('nhpulseCleanup:UnsafeQuarantine','No available managed quarantine location. Specify quarantineRoot explicitly.');
        case 'inventory'
            varargout{1}=inventory(varargin{1});
        case 'load'
            [varargout{1:nargout}]=loadReceipt(varargin{1});
        case 'save'
            nhpulseStorageInternal('writeJson',fullfile(varargin{1},'nhpulse-quarantine-entry.json'),varargin{2});
        case 'payload'
            varargout{1}=payload(varargin{1},varargin{2});
        case 'assertFile'
            entry=varargin{1}; path=varargin{2};
            if ~isfile(path)||~strcmp(nhpulseStorageInternal('hash',path),entry.sha256)
                error('nhpulseCleanup:Changed','File changed or missing: %s',path);
            end
        case 'copyNew'
            source=varargin{1}; target=varargin{2}; ensureParent(target);
            if isfile(target)||isfolder(target), error('nhpulseCleanup:Collision','Refusing to overwrite %s.',target); end
            hash=nhpulseStorageInternal('copy',source,target,[]);
            if ~strcmp(hash,nhpulseStorageInternal('hash',target))
                error('nhpulseCleanup:CopyMismatch','Copy verification failed: %s',target);
            end
            varargout{1}=hash;
        case 'moveLocal'
            source=canonical(varargin{1}); target=canonical(varargin{2}); ensureParent(target);
            if isfile(target)||isfolder(target), error('nhpulseCleanup:Collision','Refusing to overwrite %s.',target); end
            sourceStore=java.nio.file.Files.getFileStore(java.io.File(source).toPath());
            targetStore=java.nio.file.Files.getFileStore(java.io.File(fileparts(target)).toPath());
            if ~sourceStore.equals(targetStore)
                error('nhpulseCleanup:DifferentFilesystem', ...
                    'Quarantine/restore requires the same filesystem. Choose a quarantine library on the source volume.');
            end
            nhpulseStorageInternal('moveNew',source,target);
        case 'replace'
            source=varargin{1}; target=varargin{2}; ensureParent(target);
            temporary=[tempname(fileparts(target)) '.tmp'];
            cleanup=onCleanup(@() removeTemporary(temporary));
            hash=nhpulseStorageInternal('copy',source,temporary,[]);
            if ~strcmp(hash,nhpulseStorageInternal('hash',temporary)), error('nhpulseCleanup:CopyMismatch','Metadata copy failed.'); end
            [ok,message]=movefile(temporary,target,'f');
            if ~ok, error('nhpulseCleanup:WriteFailed','%s',message); end
        case 'lock'
            folder=varargin{1}; lock=fullfile(folder,'.operation-lock');
            if ~java.io.File(lock).mkdir(), error('nhpulseCleanup:Busy','Another lifecycle operation holds %s.',lock); end
            varargout{1}=onCleanup(@() releaseLock(lock));
        otherwise, error('nhpulseCleanup:UnknownAction','Unknown cleanup operation.');
    end
end
function [receipt,folder]=loadReceipt(path)
    path=canonical(path);
    if isfolder(path), folder=path; path=fullfile(folder,'nhpulse-quarantine-entry.json');
    else, folder=fileparts(path); end
    library=fileparts(folder);
    if ~isfile(fullfile(library,'nhpulse-quarantine.json'))|| ...
            ~strcmp(path,fullfile(folder,'nhpulse-quarantine-entry.json'))
        error('nhpulseCleanup:NotQuarantine','Choose an entry in a managed NHPulse quarantine library.');
    end
    meta=dir(path);
    if ~isscalar(meta)||meta.bytes>64*1024^2, error('nhpulseCleanup:BadReceipt','Missing or oversized quarantine receipt.'); end
    receipt=jsondecode(fileread(path));
    if ~isstruct(receipt)||~isscalar(receipt)||~all(isfield(receipt, ...
            {'schema','schemaVersion','id','status','sourceRoots','files','directories','metadata','managedFiles'}))|| ...
            ~strcmp(receipt.schema,'nhpulse.quarantineEntry')||receipt.schemaVersion~=1
        error('nhpulseCleanup:BadReceipt','Unsupported quarantine receipt.');
    end
    if ~strcmp(receipt.id,lastPart(folder)), error('nhpulseCleanup:BadReceipt','Entry identity does not match its folder.'); end
    paths={};
    for k=1:numel(receipt.managedFiles)
        file=receipt.managedFiles(k); target=payload(folder,file.relativePath);
        if any(cellfun(@(p) same(p,target),paths)), error('nhpulseCleanup:BadReceipt','Duplicate payload path.'); end
        paths{end+1}=target; %#ok<AGROW>
        if isempty(regexp(file.sha256,'^[0-9a-f]{64}$','once')), error('nhpulseCleanup:BadReceipt','Invalid payload checksum.'); end
    end
    for k=1:numel(receipt.files)
        item=receipt.files(k); target=payload(folder,item.relativePath);
        validateSource(item.source,receipt.sourceRoots);
        if ~any(cellfun(@(p) same(p,target),paths)), error('nhpulseCleanup:BadReceipt','Unlisted file payload.'); end
    end
    for k=1:numel(receipt.directories)
        item=receipt.directories(k); payload(folder,item.relativePath); validateSource(item.source,receipt.sourceRoots);
    end
    for k=1:numel(receipt.metadata)
        item=receipt.metadata(k); validateSource(item.source,receipt.sourceRoots);
        for relative={item.beforePath,item.afterPath}
            target=payload(folder,relative{1});
            if ~any(cellfun(@(p) same(p,target),paths)), error('nhpulseCleanup:BadReceipt','Unlisted metadata payload.'); end
        end
    end
end
function validateSource(path,roots)
    roots=cellstr(roots); original=char(path); path=canonical(path);
    if ~same(original,path)||~any(cellfun(@(r) inside(path,r),roots))||nhpulseSoftwareReference(path,'')
        error('nhpulseCleanup:BadReceipt','Source path is outside the recorded data roots or is software.');
    end
    for k=1:numel(roots), nhpulseCleanupInternal('projectRootForRestore',roots{k}); end
end
function path=payload(folder,relative)
    relative=char(relative);
    if isempty(regexp(relative,'^(payload|metadata)/','once'))|| ...
            ~isempty(regexp(relative,'(^|[\\/])\.\.([\\/]|$)|^[\\/]|:','once'))
        error('nhpulseCleanup:BadReceipt','Unsafe quarantine-relative path.');
    end
    path=canonical(fullfile(folder,strrep(relative,'/',filesep)));
    if ~inside(path,folder)||same(path,folder), error('nhpulseCleanup:BadReceipt','Payload escapes the quarantine entry.'); end
end
function files=inventory(root)
    root=canonical(root); stack={root}; files={}; seen={};
    while ~isempty(stack)
        folder=stack{end}; stack(end)=[]; resolved=canonical(folder);
        if ~inside(resolved,root)||any(strcmp(seen,resolved))
            error('nhpulseCleanup:LinkedDirectory','Linked/recursive directory in selected project: %s',folder);
        end
        seen{end+1}=resolved; listing=dir(folder); %#ok<AGROW>
        for k=1:numel(listing)
            item=listing(k); if ismember(item.name,{'.','..'}), continue; end
            path=fullfile(folder,item.name); real=canonical(path);
            if ~inside(real,root), error('nhpulseCleanup:LinkedDirectory','A path leaves the selected project: %s',path); end
            lexical=char(java.io.File(path).toPath().toAbsolutePath().normalize().toString());
            if ~same(real,lexical)
                error('nhpulseCleanup:LinkedDirectory','Linked files/directories are not eligible for whole-folder lifecycle operations: %s',path);
            end
            if item.isdir
                if ismember(item.name,{'.git','lib'})||isfile(fullfile(path,'nhpulse-quarantine.json'))
                    error('nhpulseCleanup:ProtectedDirectory','Protected software/quarantine directory inside project: %s',path);
                end
                stack{end+1}=path; %#ok<AGROW>
            else, files{end+1}=real; end %#ok<AGROW>
        end
    end
    files=sort(files);
end
function ensureParent(path)
    parent=fileparts(path); if ~isfolder(parent), mkdir(parent); end
end
function removeTemporary(path), if isfile(path), delete(path); end; end
function releaseLock(path), if isfolder(path), rmdir(path); end; end
function value=lastPart(path), [~,value]=fileparts(path); end
function value=canonical(path), value=nhpulseStorageInternal('canonical',path); end
function value=inside(path,root), value=nhpulseStorageInternal('inside',path,root); end
function value=same(a,b), value=nhpulseStorageInternal('same',a,b); end
