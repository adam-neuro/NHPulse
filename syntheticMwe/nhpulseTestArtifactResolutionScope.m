function report=nhpulseTestArtifactResolutionScope()
% Resolve only the selected input/ancestors, with fresh content hashes each time.
    root=tempname; mkdir(root); cleanup=onCleanup(@() rmdir(root,'s'));
    context=nhpulseCreateProjectContext(root,'scope-test');
    files=cell(1,4);
    for i=1:4, files{i}=fullfile(root,sprintf('file%d.bin',i)); bytes(files{i},uint8(i)); end
    nhpulseRecordArtifact(root,context.runId,'a','extension.input',files{1});
    nhpulseRecordArtifact(root,context.runId,'b','extension.input',files{2},'parentKeys',{'a'});
    nhpulseRecordArtifact(root,context.runId,'c','extension.input',files{3},'parentKeys',{'a','b'});
    nhpulseRecordArtifact(root,context.runId,'unrelated','extension.result',files{4});
    m=nhpulseLoadManifest(context.manifestFile);
    % If an unrelated file were fingerprinted, this sentinel would throw.
    m.artifacts(4).contentFingerprint.algorithm='test-must-not-be-read';
    nhpulseSaveManifest(m);
    h=nhpulseResolveArtifact(context,'c'); assert(strcmp(h.status,'current'));
    h=nhpulseResolveArtifact(context,'a'); assert(strcmp(h.status,'current'));
    reject(@() nhpulseCheckManifest(m,'verbose',false),'nhpulseManifest:BadFingerprintMode');
    % Same-sized ancestor edits must not be masked by a verification cache.
    bytes(files{1},uint8(9));
    reject(@() nhpulseResolveArtifact(context,'c'),'nhpulseResolveArtifact:ArtifactNotCurrent');
    h=nhpulseResolveArtifact(context,'c','requireCurrent',false); assert(strcmp(h.status,'stale'));
    bytes(files{1},uint8(1));
    h=nhpulseResolveArtifact(context,'c'); assert(strcmp(h.status,'current'));
    % Missing parents and cycles must still be seen through the closure.
    broken=m; broken.artifacts(1)=[]; nhpulseSaveManifest(broken);
    reject(@() nhpulseResolveArtifact(context,'c'),'nhpulseResolveArtifact:ArtifactNotCurrent');
    cycle=m; cycle.artifacts(1).parents=nhpulseArtifactRef(cycle.artifacts(3)); nhpulseSaveManifest(cycle);
    reject(@() nhpulseResolveArtifact(context,'c'),'nhpulseResolveArtifact:ArtifactNotCurrent');
    report=struct('passed',true); disp('Artifact ancestor-only verification self-test: PASS');
end
function bytes(file,data)
    fid=fopen(file,'wb'); cleanup=onCleanup(@() fclose(fid)); fwrite(fid,data,'uint8');
end
function reject(call,id)
    caught=false;
    try, call(); catch err, if ~strcmp(err.identifier,id), rethrow(err); end; caught=true; end
    assert(caught,['Expected ' id]);
end
