function report=nhpulseVerifyBackup(folder,varargin)
% NHPULSEVERIFYBACKUP Verify stored SHA-256 hashes without original sources.
% report=nhpulseVerifyBackup(folder) never modifies the snapshot.
    p=inputParser;
    addParameter(p,'progressFcn',[],@(x) isempty(x)||isa(x,'function_handle'));
    addParameter(p,'requireComplete',true,@(x) islogical(x)&&isscalar(x));
    addParameter(p,'verbose',true,@(x) islogical(x)&&isscalar(x));
    parse(p,varargin{:}); opts=p.Results;
    folder=nhpulseStorageInternal('canonical',folder); file=fullfile(folder,'nhpulse-backup.json');
    if ~isfile(file), error('nhpulseVerifyBackup:MissingReceipt','Backup receipt not found: %s',file); end
    receipt=jsondecode(fileread(file));
    if ~isstruct(receipt)||~isscalar(receipt)||~all(isfield(receipt,{'schema','schemaVersion','status','files'}))|| ...
            ~strcmp(receipt.schema,'nhpulse.backup')||receipt.schemaVersion~=1
        error('nhpulseVerifyBackup:InvalidReceipt','Unsupported backup receipt.');
    end
    files=receipt.files;
    if isempty(files)||~isstruct(files)||~all(isfield(files,{'relativePath','bytes','sha256'}))
        error('nhpulseVerifyBackup:InvalidReceipt','Backup receipt must list nonempty, checksummed files.');
    end
    destinations=cell(1,numel(files));
    for f=1:numel(files)
        relative=files(f).relativePath;
        if ~ischar(relative)||isempty(regexp(relative,'^(data/[0-9]+/|external/[0-9a-f]+/)','once'))|| ...
                contains(relative,'\')||any(strcmp(strsplit(relative,'/'),'..'))|| ...
                ~ischar(files(f).sha256)||isempty(regexp(files(f).sha256,'^[0-9a-f]{64}$','once'))|| ...
                ~isnumeric(files(f).bytes)||~isscalar(files(f).bytes)||~isfinite(files(f).bytes)||files(f).bytes<0
            error('nhpulseVerifyBackup:InvalidReceipt','Unsafe or incomplete file entry in backup receipt.');
        end
        destinations{f}=nhpulseStorageInternal('canonical',fullfile(folder,strrep(relative,'/',filesep)));
        if ~nhpulseStorageInternal('inside',destinations{f},folder)
            error('nhpulseVerifyBackup:UnsafePath','Backup entry resolves outside its snapshot.');
        end
    end
    keys=cellfun(@lower,destinations,'UniformOutput',false);
    if numel(unique(keys))~=numel(keys), error('nhpulseVerifyBackup:InvalidReceipt','Duplicate snapshot paths.'); end
    checks=struct('relativePath',{},'passed',{},'message',{}); total=sum([files.bytes]); done=0;
    for f=1:numel(files)
        emit(opts,f,numel(files),done,total,sprintf('Verifying backup file %d/%d: %s',f,numel(files),files(f).relativePath));
        passed=false; message='File missing'; path=destinations{f};
        if isfile(path)
            meta=dir(path);
            if meta.bytes~=files(f).bytes, message='Byte count differs';
            else
                hash=nhpulseStorageInternal('hash',path,@(bytes) emit(opts,f,numel(files),done+bytes,total,'Verifying backup bytes...'));
                passed=strcmp(hash,files(f).sha256); message='SHA-256 mismatch';
                if passed, message='SHA-256 verified'; end
            end
        end
        checks(end+1)=struct('relativePath',files(f).relativePath,'passed',passed,'message',message); %#ok<AGROW>
        done=done+files(f).bytes;
    end
    complete=strcmp(receipt.status,'verified')&&isempty(regexpi(folder,'\.partial-[0-9a-f]{8}$','once'));
    report=struct('schema','nhpulse.backupVerification','folder',folder, ...
        'passed',all([checks.passed])&&(~opts.requireComplete||complete), ...
        'complete',complete,'checks',checks,'verifiedBytes',sum([files([checks.passed]).bytes]), ...
        'notice','Checks stored file bytes, not scientific validity, authenticity, or project relocatability.');
    if opts.verbose, fprintf('NHPulse backup verification: %d/%d files verified; complete=%d; passed=%d\n',nnz([checks.passed]),numel(files),complete,report.passed); end
end
function emit(opts,index,count,done,total,message)
    if ~isempty(opts.progressFcn)
        opts.progressFcn(struct('phase','verify','fileIndex',index,'fileCount',count, ...
            'bytesDone',done,'totalBytes',total,'message',message));
    end
end
