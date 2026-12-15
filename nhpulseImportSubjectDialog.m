function request=nhpulseImportSubjectDialog(initialFolder)
% NHPULSEIMPORTSUBJECTDIALOG Collect real-subject prepared-data inputs.
    request=struct('accepted',false); finished=false;
    if nargin<1 || ~isfolder(initialFolder), initialFolder=pwd; end
    fig=acsUiFigure('Name','Import real subject','WindowStyle','modal','Visible','off', ...
        'Position',[100 100 850 540],'Tag','nhpulseRealSubjectImport','CloseRequestFcn',@cancel);
    cleanup=onCleanup(@() closeDialog(fig));
    g=uigridlayout(fig,[9 3]); g.ColumnWidth={155,'1x',90};
    g.RowHeight={34,34,34,34,34,34,34,'1x',38}; g.Scrollable='on';
    labels={'Project data folder','Subject ID','Run name','Working T1 (.nii)', ...
        'ROAST labels (.nii)','Head surface mask (.nii)','Phone scan (.ply)'};
    values={initialFolder,'subject01','Real-subject cap','','','',''};
    controls=cell(1,7);
    for i=1:7
        l=uilabel(g,'Text',labels{i}); l.Layout.Row=i; l.Layout.Column=1;
        controls{i}=uieditfield(g,'text','Value',values{i}); controls{i}.Layout.Row=i; controls{i}.Layout.Column=2;
        if ismember(i,[1 4 5 6 7])
            b=uibutton(g,'Text','Browse...','ButtonPushedFcn',@(~,~) browse(i)); b.Layout.Row=i; b.Layout.Column=3;
        else
            controls{i}.Layout.Column=[2 3];
        end
    end
    info=uitextarea(g,'Editable','off','Value',{ ...
        'Select prepared, aligned anatomy and original ROAST labels (0-6). Inputs are copied and verified in a new run; existing files are not overwritten.', ...
        'The optional head surface mask preserves the whole-head boundary used for scalp extraction. Without it, the tissue-label envelope is used.', ...
        'Phone scans must be ASCII PLY in millimeters. Select either the raw scan or a cropped head scan. Registration and warping follow in the workflow.', ...
        'This does not convert DICOMs or run SPM segmentation. Keep subject data local.'});
    info.Layout.Row=8; info.Layout.Column=[1 3];
    buttons=uigridlayout(g,[1 2]); buttons.Layout.Row=9; buttons.Layout.Column=[2 3]; buttons.Padding=[0 0 0 0];
    uibutton(buttons,'Text','Cancel','ButtonPushedFcn',@cancel);
    uibutton(buttons,'Text','Import','ButtonPushedFcn',@accept);
    fig.Visible='on'; if ~finished, uiwait(fig); end; closeDialog(fig);
    function browse(row)
        focusGuard=onCleanup(@() restoreWizardFocus(fig));
        if row==1
            folder=uigetdir(initialFolder,'Choose the project data folder (existing inputs may remain here)');
            if ~isequal(folder,0), controls{row}.Value=folder; initialFolder=folder; end
        else
            filter={'*.nii','Uncompressed NIfTI'}; if row==7, filter={'*.ply','Phone scan PLY'}; end
            [name,folder]=uigetfile(filter,labels{row},initialFolder);
            if ~isequal(name,0), controls{row}.Value=fullfile(folder,name); initialFolder=folder; end
        end
    end
    function accept(~,~)
        if isempty(strtrim(controls{1}.Value)) || isempty(strtrim(controls{2}.Value)) || isempty(strtrim(controls{3}.Value))
            uialert(fig,'Specify a project folder, subject ID, and run name.','Missing information'); return;
        end
        for row=4:7
            value=strtrim(controls{row}.Value);
            if (row<=5 || ~isempty(value)) && ~isfile(value)
                uialert(fig,['Select an existing file for ' labels{row} '.'],'Missing input'); return;
            end
        end
        request=struct('accepted',true,'projectRoot',strtrim(controls{1}.Value), ...
            'subjectId',strtrim(controls{2}.Value),'runLabel',strtrim(controls{3}.Value), ...
            'inputs',struct('t1File',controls{4}.Value,'maskFile',controls{5}.Value, ...
            'surfaceMaskFile',controls{6}.Value,'phoneScanFile',controls{7}.Value));
        finished=true; uiresume(fig); fig.Visible='off'; drawnow;
    end
    function cancel(~,~), finished=true; uiresume(fig); fig.Visible='off'; end
end
function closeDialog(fig)
    if isgraphics(fig), delete(fig); end
end
function restoreWizardFocus(fig)
    if ~isgraphics(fig,'figure') || ~strcmp(fig.Visible,'on'), return; end
    figure(fig);
    % The native picker can finish its window-manager transition after return.
    nhpulseRestoreAppFocus(fig,findall(groot,'Type','figure'));
end
