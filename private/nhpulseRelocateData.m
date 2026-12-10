function [value,references,changed]=nhpulseRelocateData(mode,value,context)
% Walk data-only report metadata; never evaluate code or serialized callbacks.
    references=struct('path',{},'kind',{},'field',{}); changed=false;
    value=walk(value,'');
    function result=walk(input,field)
        result=input;
        if strcmp(field,'duplicatedFrom'), return; end % inert lineage, not runtime paths
        if any(strcmp(field,{'label','runLabel','subjectId','runId','artifactId','artifactKey'})), return; end
        if isstruct(input)
            names=fieldnames(input);
            for i=1:numel(input)
                for j=1:numel(names), result(i).(names{j})=walk(input(i).(names{j}),names{j}); end
            end
        elseif iscell(input)
            for i=1:numel(input), result{i}=walk(input{i},field); end
        elseif ischar(input)
            if isrow(input)||isempty(input), result=text(input,field);
            else
                rows=cell(size(input,1),1);
                for i=1:size(input,1), rows{i}=text(deblank(input(i,:)),field); end
                if ~isequal(rows,cellstr(input)), result=char(rows); end
            end
        elseif isstring(input)
            for i=1:numel(input)
                if ~ismissing(input(i)), result(i)=string(text(char(input(i)),field)); end
            end
        elseif iscategorical(input)
            names=categories(input); updated=names;
            for i=1:numel(names), updated{i}=text(names{i},field); end
            if ~isequal(names,updated), result=renamecats(input,names,updated); end
        elseif istable(input)||istimetable(input)
            for name=input.Properties.VariableNames, result.(name{1})=walk(input.(name{1}),name{1}); end
            result.Properties.UserData=walk(input.Properties.UserData,'UserData');
        elseif isa(input,'function_handle')
            error('nhpulseDuplicateProject:UnsupportedMetadata','Serialized callback in %s (%s). Remove the callback from the saved report before duplicating.',context.file,field);
        elseif isa(input,'matlab.graphics.Graphics')
            result=[]; changed=true;
        elseif ~(isnumeric(input)||islogical(input)||isempty(input)|| ...
                any(strcmp(class(input),{'triangulation','delaunayTriangulation','affine3d', ...
                'rigid3d','affinetform3d','datetime','duration','calendarDuration'})))
            error('nhpulseDuplicateProject:UnsupportedMetadata','Unsupported object %s in %s (%s).',class(input),context.file,field);
        end
    end
    function output=text(input,field)
        output=input; if isempty(input), return; end
        shared=~isempty(regexpi(field,'^(nhpulseRoot|roastRoot|spmPath|iso2meshPath|cvxPath|dicomDir|.*Executable)$','once'));
        path=''; absolute=~isempty(regexp(input,'^([A-Za-z]:[\\/]|/|\\\\)','once'));
        if absolute && ~contains(input,newline)&&~strcmp(field,'documentText')
            path=input;
        elseif ~isempty(regexpi(field,'(File|Path|Dir|Folder|Root|Mat)$','once')) && ...
                (~isempty(regexp(input,'[\\/]|\.[A-Za-z0-9]+$','once'))|| ...
                ~isempty(regexpi(field,'(Dir|Folder|Root)$','once')))
            path=fullfile(fileparts(context.file),strrep(input,'/',filesep));
        end
        if ~isempty(path)
            % Foreign-machine paths cannot be interpreted as local filenames.
            if ~ispc&&~isempty(regexp(path,'^[A-Za-z]:[\\/]','once'))
                if shared
                    references(end+1)=struct('path',path,'kind','shared environment/raw input','field',field); return;
                end
                error('nhpulseDuplicateProject:ForeignPath','Foreign-machine path in %s: %s',context.file,path);
            end
            path=nhpulseStorageInternal('canonical',path);
            kind='missing'; if isfile(path), kind='file'; elseif isfolder(path), kind='directory'; end
            if shared, kind='shared environment/raw input'; end
            references(end+1)=struct('path',path,'kind',kind,'field',field); %#ok<AGROW>
            if strcmp(mode,'rewrite')&&~shared, output=mapPath(path); end
        elseif strcmp(mode,'rewrite')
            % Command/configuration text may embed paths rather than be a path.
            output=replaceRoots(input,context.mapping);
        end
        if ~strcmp(output,input), changed=true; end
    end
    function output=mapPath(path)
        mapping=context.mapping; output='';
        for m=1:numel(mapping)
            if nhpulseStorageInternal('inside',path,mapping(m).source)
                if nhpulseStorageInternal('same',path,mapping(m).source), output=mapping(m).destination;
                else
                    relative=nhpulseStorageInternal('relative',path,mapping(m).source);
                    output=fullfile(mapping(m).destination,strrep(relative,'/',filesep));
                end
                return;
            end
        end
        error('nhpulseDuplicateProject:UnplannedReference','Reference changed since preview in %s: %s',context.file,path);
    end
end

function value=replaceRoots(value,mapping)
    matches=struct('first',{},'last',{},'replacement',{});
    for m=1:numel(mapping)
        for separator={'\','/'}
            old=strrep(strrep(mapping(m).source,'\',separator{1}),'/',separator{1});
            replacement=strrep(strrep(mapping(m).destination,'\',separator{1}),'/',separator{1});
            pattern=[regexptranslate('escape',old) '(?=$|[\\/''"\s])'];
            if ispc, [starts,ends]=regexpi(value,pattern); else, [starts,ends]=regexp(value,pattern); end
            for i=1:numel(starts)
                if ~any(arrayfun(@(entry) starts(i)<=entry.last&&ends(i)>=entry.first,matches))
                    matches(end+1)=struct('first',starts(i),'last',ends(i),'replacement',replacement); %#ok<AGROW>
                end
            end
        end
    end
    [~,order]=sort([matches.first],'descend');
    for i=reshape(order,1,[])
        match=matches(i); value=[value(1:match.first-1) match.replacement value(match.last+1:end)];
    end
end
