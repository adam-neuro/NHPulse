function references=nhpulseRelocateFile(mode,source,target,mapping,maxBytes)
% Inspect/rewrite metadata variables without loading large numeric matrices.
    references=struct('path',{},'kind',{},'field',{});
    [~,name,extension]=fileparts(source);
    context=struct('file',source,'mapping',mapping);
    if strcmp(name,'nhpulse-manifest'), return; end % graph handled separately
    if strcmp(name,'display-names')&&strcmpi(extension,'.json'), return; end
    if contains(source,[filesep '.nhpulse' filesep 'duplication-history' filesep])||strcmp(name,'duplication'), return; end
    if strcmpi(extension,'.mat')
        variables=whos('-file',target);
        for k=1:numel(variables)
            item=variables(k);
            if any(strcmp(item.class,{'double','single','logical','uint8','uint16','uint32','uint64', ...
                    'int8','int16','int32','int64','triangulation','delaunayTriangulation', ...
                    'affine3d','rigid3d','affinetform3d','datetime','duration','calendarDuration','polyshape'})), continue; end
            graphics=startsWith(item.class,'matlab.graphics')||startsWith(item.class,'matlab.ui.');
            if graphics
                % Plot variables contain no dependency metadata. Deserializing
                % them merely to discard them can resurrect saved QC windows.
                if strcmp(mode,'rewrite')
                    data=struct(); data.(item.name)=[];
                    save(target,'-struct','data','-append');
                end
                continue;
            end
            if ~graphics&&~any(strcmp(item.class,{'struct','cell','char','string','table','timetable','categorical'}))
                error('nhpulseDuplicateProject:UnsupportedMetadata','Unsupported saved class %s in %s (%s).',item.class,source,item.name);
            end
            if item.bytes>maxBytes
                error('nhpulseDuplicateProject:MetadataLimit','Metadata variable %s in %s exceeds %.0f MiB. Increase maxMetadataBytes only if sufficient memory is available.',item.name,source,maxBytes/1024^2);
            end
            data=acsLoadDataReport(target,item.name);
            [value,refs,changed]=nhpulseRelocateData(mode,data.(item.name),context);
            references=[references refs]; %#ok<AGROW>
            if strcmp(mode,'rewrite')&&(changed||any(strcmp(item.class,{'struct','cell','table','timetable'}))||graphics)
                data.(item.name)=value; save(target,'-struct','data','-append');
            end
        end
    elseif strcmpi(extension,'.json')
        meta=dir(target); if meta.bytes==0, return; end % no path values to relocate
        checkSize(target,maxBytes); data=jsondecode(fileread(target));
        [data,references,changed]=nhpulseRelocateData(mode,data,context);
        if strcmp(mode,'rewrite')&&changed, nhpulseStorageInternal('writeJson',target,data); end
    elseif any(strcmpi(extension,{'.txt','.csv','.tsv','.ini','.cfg','.geo','.pro','.m','.log'}))
        checkSize(target,maxBytes); text=fileread(target);
        quoted=regexp(text,'["'']([^"''\r\n]+)["'']','tokens');
        for k=1:numel(quoted)
            value=quoted{k}{1};
            if ~isempty(regexp(value,'^([A-Za-z]:[\\/]|/|\\\\)','once'))
                [~,refs]=nhpulseRelocateData('scan',value,context); references=[references refs]; %#ok<AGROW>
            end
        end
        if strcmp(mode,'rewrite')
            % Raw documents are not single path values; only mapped prefixes.
            context.file=source;
            [updated,~,changed]=nhpulseRelocateData('rewrite',struct('documentText',text),context);
            if changed
                fid=fopen(target,'w','n','UTF-8');
                if fid<0, error('nhpulseDuplicateProject:WriteFailed','Cannot write %s.',target); end
                cleanup=onCleanup(@() fclose(fid)); fprintf(fid,'%s',updated.documentText);
            end
        end
    end
end
function checkSize(file,limit)
    meta=dir(file);
    if meta.bytes>limit, error('nhpulseDuplicateProject:MetadataLimit','Text metadata exceeds the inspection limit: %s',file); end
end
