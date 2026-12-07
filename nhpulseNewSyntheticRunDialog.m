function request = nhpulseNewSyntheticRunDialog(mode, projectRoot, subject)
% NHPULSENEWSYNTHETICRUNDIALOG Collect setup choices without writing products.
    request=struct('accepted',false);
    finished=false;
    isNewProject=strcmp(mode,'newProject');
    if isNewProject, title='New synthetic project'; else, title='New synthetic run'; end
    fig=acsUiFigure('Name',title,'WindowStyle','modal','Visible','off', ...
        'Position',[100 100 640 430],'Tag','nhpulseSyntheticSetup', ...
        'CloseRequestFcn',@cancel);
    cleanup=onCleanup(@() closeDialog(fig));
    grid=uigridlayout(fig,[8 3]);
    grid.ColumnWidth={135,'1x',85};
    grid.RowHeight={32,32,32,32,32,30,'1x',36};
    grid.Padding=[16 14 16 14];
    if isNewProject, label('Parent folder',1); else, label('Project folder',1); end
    folder=uieditfield(grid,'text','Value',projectRoot);
    folder.Layout.Row=1; folder.Layout.Column=2;
    browse=uibutton(grid,'Text','Browse...','ButtonPushedFcn',@chooseFolder);
    browse.Layout.Row=1; browse.Layout.Column=3;
    label('New subfolder',2);
    name=uieditfield(grid,'text','Value','syntheticProject');
    name.Layout.Row=2; name.Layout.Column=[2 3];
    if ~isNewProject
        folder.Editable='off'; browse.Enable='off'; name.Value=''; name.Enable='off';
    end
    label('Subject ID',3);
    subjectField=uieditfield(grid,'text','Value',subject);
    subjectField.Layout.Row=3; subjectField.Layout.Column=[2 3];
    if ~isNewProject, subjectField.Editable='off'; end
    label('Run name',4);
    runName=uieditfield(grid,'text','Value','Synthetic cap design');
    runName.Layout.Row=4; runName.Layout.Column=[2 3];
    label('Workflow preset',5);
    preset=uidropdown(grid,'Items',{'Guided / dummy','Fast / dummy','ROAST / real solves'}, ...
        'ItemsData',{'syntheticReviewer','syntheticFast','syntheticRoast'});
    preset.Layout.Row=5; preset.Layout.Column=[2 3];
    build=uicheckbox(grid,'Text','Build initial scalp model','Value',true);
    build.Layout.Row=6; build.Layout.Column=[1 2];
    preview=uicheckbox(grid,'Text','Show QC','Value',true);
    preview.Layout.Row=6; preview.Layout.Column=3;
    if isNewProject
        description='Create small synthetic anatomy and tissue labels in a new project folder. The selected preset is saved for later workflow stages.';
    else
        description='Reuse the selected run''s verified synthetic anatomy and tissue labels. This run gets its own workflow configuration and output files; the source run is preserved.';
    end
    info=uitextarea(grid,'Editable','off','Value',{description});
    info.Layout.Row=7; info.Layout.Column=[1 3];
    buttons=uigridlayout(grid,[1 2]);
    buttons.Layout.Row=8; buttons.Layout.Column=[2 3]; buttons.Padding=[0 0 0 0];
    uibutton(buttons,'Text','Cancel','ButtonPushedFcn',@cancel);
    uibutton(buttons,'Text','Create','ButtonPushedFcn',@accept);
    setappdata(fig,'nhpulseSetupReady',true);
    fig.Visible='on';
    if ~finished, uiwait(fig); end
    closeDialog(fig);

    function label(text,row)
        control=uilabel(grid,'Text',text); control.Layout.Row=row; control.Layout.Column=1;
    end
    function chooseFolder(~,~)
        initial=folder.Value;
        if ~isfolder(initial), initial=pwd; end
        chosen=uigetdir(initial,'Select the parent folder for the new project');
        if ~isequal(chosen,0), folder.Value=chosen; end
    end
    function accept(~,~)
        destination=strtrim(folder.Value);
        if ~isfolder(destination)
            uialert(fig,'Choose an existing parent/project folder.','Folder not found'); return;
        end
        if isNewProject
            component=strtrim(name.Value);
            if isempty(regexp(component,'^[A-Za-z0-9][A-Za-z0-9 _-]*$','once'))
                uialert(fig,'Enter a subfolder name using letters, numbers, spaces, underscores, or hyphens.','Invalid folder'); return;
            end
            destination=fullfile(destination,component);
            if isfolder(destination)
                entries=dir(destination);
                if any(~ismember({entries.name},{'.','..'}))
                    uialert(fig,'The new project folder must be empty. Choose another subfolder name.','Folder already in use'); return;
                end
            end
        end
        if isempty(strtrim(runName.Value)) || ...
                isempty(regexp(subjectField.Value,'^[A-Za-z0-9][A-Za-z0-9_-]*$','once'))
            uialert(fig,'Enter a run name and a subject ID containing letters, numbers, underscores, or hyphens.','Missing setup values'); return;
        end
        request=struct('accepted',true,'projectRoot',destination,'mode',mode, ...
            'subjectId',subjectField.Value,'runLabel',runName.Value,'preset',preset.Value, ...
            'buildScalp',build.Value,'showFigures',preview.Value);
        finished=true;
        uiresume(fig);
    end
    function cancel(varargin)
        request=struct('accepted',false); finished=true; uiresume(fig);
    end
end
function closeDialog(fig)
    if isgraphics(fig), delete(fig); end
end
