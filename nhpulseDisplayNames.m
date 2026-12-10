function [value,info]=nhpulseDisplayNames(action,projectRoot,varargin)
% NHPULSEDISPLAYNAMES Persist presentation-only names outside scientific files.
% entries=nhpulseDisplayNames('load',root)
% [name,info]=nhpulseDisplayNames('get',root,kind,key)
% nhpulseDisplayNames('set',root,kind,key,name,'expectedRevision',info.revision)
% Kinds: project, subject, run, artifact. Blank name resets the override.
% Run key=runId; artifact key=[runId ':' artifactId]. IDs/paths never change.
    root=nhpulseStorageInternal('canonical',projectRoot);
    if ~isfolder(root), error('nhpulseDisplayNames:MissingRoot','Project folder not found: %s',root); end
    file=fullfile(root,'.nhpulse','display-names.json');
    if ~nhpulseStorageInternal('inside',file,root)
        error('nhpulseDisplayNames:OutsideRoot','Display-name metadata resolves outside this project.');
    end
    [entries,revision]=readNames(file); info=struct('file',file,'revision',revision);
    if strcmp(action,'load'), value=entries; return; end
    if numel(varargin)<2, error('nhpulseDisplayNames:MissingKey','Specify a kind and stable key.'); end
    kind=validatestring(varargin{1},{'project','subject','run','artifact'}); key=char(varargin{2});
    if isempty(key), error('nhpulseDisplayNames:MissingKey','The stable key cannot be empty.'); end
    match=find(strcmp({entries.kind},kind)&strcmp({entries.key},key),1);
    value=''; if ~isempty(match), value=entries(match).name; end
    if strcmp(action,'get'), return; end
    if ~strcmp(action,'set'), error('nhpulseDisplayNames:BadAction','Use load, get, or set.'); end
    if numel(varargin)<3, error('nhpulseDisplayNames:MissingName','Specify the display name, or blank to reset.'); end
    name=varargin{3};
    if ~(ischar(name)&&(isrow(name)||isempty(name)))&&~(isstring(name)&&isscalar(name))
        error('nhpulseDisplayNames:BadName','Use one line of text.');
    end
    name=strtrim(char(name));
    if numel(name)>160||any(double(name)<32)||any(double(name)==127)
        error('nhpulseDisplayNames:BadName','Use a single-line name of at most 160 characters.');
    end
    p=inputParser; addParameter(p,'expectedRevision',revision,@(x) ischar(x)||isstring(x));
    parse(p,varargin{4:end}); expected=char(p.Results.expectedRevision);
    folder=fileparts(file); if ~isfolder(folder), mkdir(folder); end
    lock=fullfile(folder,'display-names.lock');
    if ~java.io.File(lock).mkdir()
        error('nhpulseDisplayNames:Busy','Display names are locked by another edit. Retry after it finishes: %s',lock);
    end
    cleanup=onCleanup(@() releaseLock(lock));
    [entries,revision]=readNames(file);
    if ~strcmp(expected,revision)
        error('nhpulseDisplayNames:Changed','Display names changed since the dialog opened. Refresh and retry.');
    end
    match=find(strcmp({entries.kind},kind)&strcmp({entries.key},key),1);
    if ~isempty(match), entries(match)=[]; end
    if ~isempty(name), entries(end+1)=struct('kind',kind,'key',key,'name',name); end
    record=struct('schema','nhpulse.displayNames','schemaVersion',1,'entries',entries);
    nhpulseStorageInternal('writeJson',file,record);
    value=name; info.revision=nhpulseStorageInternal('hash',file);
end
function [entries,revision]=readNames(file)
    entries=struct('kind',{},'key',{},'name',{}); revision='absent';
    if ~isfile(file), return; end
    meta=dir(file);
    if meta.bytes>1024^2, error('nhpulseDisplayNames:Invalid','Display-name metadata is unexpectedly large.'); end
    fid=fopen(file,'rb');
    if fid<0, error('nhpulseDisplayNames:Invalid','Cannot read display-name metadata.'); end
    cleanup=onCleanup(@() fclose(fid)); bytes=fread(fid,1024^2+1,'*uint8');
    if numel(bytes)>1024^2, error('nhpulseDisplayNames:Invalid','Display-name metadata is unexpectedly large.'); end
    clear cleanup;
    revision=nhpulseStorageInternal('bytesHash',bytes);
    data=jsondecode(native2unicode(bytes','UTF-8'));
    if ~isstruct(data)||~isscalar(data)||~isfield(data,'schema')|| ...
            ~strcmp(data.schema,'nhpulse.displayNames')||~isfield(data,'schemaVersion')||~isequal(data.schemaVersion,1)|| ...
            ~isfield(data,'entries')
        error('nhpulseDisplayNames:Invalid','Unsupported display-name metadata: %s',file);
    end
    if ~isempty(data.entries)
        if ~isstruct(data.entries)||~all(isfield(data.entries,{'kind','key','name'}))
            error('nhpulseDisplayNames:Invalid','Invalid display-name entries.');
        end
        for k=1:numel(data.entries)
            item=data.entries(k);
            if ~ischar(item.kind)||~ismember(item.kind,{'project','subject','run','artifact'})|| ...
                    ~ischar(item.key)||isempty(item.key)||~isrow(item.key)|| ...
                    ~ischar(item.name)||~isrow(item.name)||numel(item.name)>160|| ...
                    any(double(item.name)<32)||any(double(item.name)==127)|| ...
                    any(strcmp({entries.kind},item.kind)&strcmp({entries.key},item.key))
                error('nhpulseDisplayNames:Invalid','Invalid display-name entry.');
            end
            entries(end+1)=struct('kind',item.kind,'key',item.key,'name',item.name); %#ok<AGROW>
        end
    end
end
function releaseLock(folder)
    if isfolder(folder), rmdir(folder); end
end
