function panel = nhpulseResultsPanel(parent)
% NHPULSERESULTSPANEL Host inspectable QC plot snapshots in application tabs.
% CaptureNewFigures(baseline, metadata) captures only ordinary plot figures.
% Selection tools, figures with controls/callbacks, and unsupported graphics
% remain independent windows. Originals are deleted only after a full copy.
    grid=uigridlayout(parent,[2 1]);
    grid.RowHeight={34,'1x'}; grid.Padding=[6 6 6 6];
    toolbar=uigridlayout(grid,[1 4]);
    toolbar.ColumnWidth={'1x',120,100,100}; toolbar.Padding=[0 0 0 0];
    info=uilabel(toolbar,'Text','No QC results collected.');
    popout=uibutton(toolbar,'Text','Open in window','Enable','off', ...
        'ButtonPushedFcn',@onPopout);
    closeButton=uibutton(toolbar,'Text','Close result','Enable','off', ...
        'ButtonPushedFcn',@onCloseResult);
    clearButton=uibutton(toolbar,'Text','Clear results','Enable','off', ...
        'ButtonPushedFcn',@(~,~) clearResults());
    tabs=uitabgroup(grid,'SelectionChangedFcn',@(~,~) updateSelection());
    records=struct('tab',{},'plot',{},'metadata',{});
    showEmpty();
    panel=struct('Grid',grid,'TabGroup',tabs,'InfoLabel',info, ...
        'PopoutButton',popout,'CloseButton',closeButton,'ClearButton',clearButton, ...
        'AddFigure',@addFigure,'CaptureNewFigures',@captureNewFigures, ...
        'Clear',@clearResults,'Popout',@openSelected,'Count',@countResults);

    function count=countResults()
        count=numel(records);
    end

    function result=captureNewFigures(baseline,metadata)
        current=findall(groot,'Type','figure');
        candidates=current(~ismember(current,baseline));
        result=struct('captured',0,'keptSeparate',0,'messages',{{}});
        for i=numel(candidates):-1:1
            source=candidates(i);
            if source==ancestor(grid,'figure'), continue; end
            [tab,reason]=addFigure(source,metadata);
            if ~isempty(tab)
                result.captured=result.captured+1;
            else
                result.keptSeparate=result.keptSeparate+1;
                if ~isempty(reason), result.messages{end+1}=reason; end
            end
        end
    end

    function [tab,reason]=addFigure(source,metadata)
        tab=[];
        if nargin<2, metadata=struct(); end
        [eligible,reason]=ordinaryQcFigure(source);
        if ~eligible, return; end
        metadata.sourceName=char(source.Name);
        metadata.capturedOn=char(datetime('now'));
        label=metadata.sourceName;
        if isempty(label), label='QC result'; end
        if numel(label)>46, label=[label(1:43) '...']; end
        tab=uitab(tabs,'Title',label);
        layout=uigridlayout(tab,[1 1]); layout.Padding=[0 0 0 0];
        plot=uipanel(layout,'BorderType','none','BackgroundColor',source.Color);
        try
            copyPlot(source,plot);
        catch ME
            delete(tab); tab=[];
            reason=sprintf('%s left in its own window: %s',metadata.sourceName,ME.message);
            return;
        end
        if isempty(records)
            old=tabs.Children;
            delete(old(old~=tab));
        end
        tab.UserData=metadata;
        replacement=[];
        if ~isempty(metadata.sourceName)
            for j=1:numel(records)
                old=records(j).metadata;
                keys={'sourceName','runId','stage'};
                matches=true;
                for k=1:numel(keys)
                    key=keys{k};
                    matches=matches && isfield(old,key) && isfield(metadata,key) && ...
                        isequal(old.(key),metadata.(key));
                end
                if matches, replacement=j; break; end
            end
        end
        record=struct('tab',tab,'plot',plot,'metadata',metadata);
        if isempty(replacement)
            records(end+1)=record;
        else
            oldTab=records(replacement).tab;
            records(replacement)=record;
            delete(oldTab);
        end
        tabs.SelectedTab=tab;
        updateSelection();
        delete(source);
    end

    function output=openSelected()
        output=[];
        index=selectedIndex();
        if isempty(index), return; end
        record=records(index);
        previousFigures=findall(groot,'Type','figure');
        output=acsFigure('Name',record.metadata.sourceName,'NumberTitle','off', ...
            'Color',record.plot.BackgroundColor,'Visible','off');
        try
            copyPlot(record.plot,output);
            output.Visible='on';
            nhpulseRestoreAppFocus(ancestor(grid,'figure'),previousFigures);
        catch ME
            delete(output); rethrow(ME);
        end
    end

    function onPopout(~,~)
        openSelected();
    end

    function onCloseResult(~,~)
        index=selectedIndex();
        if isempty(index), return; end
        tab=records(index).tab;
        records(index)=[];
        delete(tab);
        if isempty(records), showEmpty(); else, updateSelection(); end
    end

    function clearResults()
        records=struct('tab',{},'plot',{},'metadata',{});
        delete(tabs.Children);
        showEmpty();
    end

    function showEmpty()
        empty=uitab(tabs,'Title','No results');
        emptyGrid=uigridlayout(empty,[1 1]);
        uitextarea(emptyGrid,'Editable','off','Value', ...
            {'QC plots from app stages appear here. Interactive selection tools stay in separate windows.'});
        tabs.SelectedTab=empty;
        updateSelection();
    end

    function index=selectedIndex()
        index=[];
        for j=1:numel(records)
            if records(j).tab==tabs.SelectedTab, index=j; return; end
        end
    end

    function updateSelection()
        index=selectedIndex();
        enabled='off';
        info.Text='No QC results collected.'; info.Tooltip='';
        if ~isempty(index)
            enabled='on';
            m=records(index).metadata;
            fields={'subjectId','runId','stage'}; parts={};
            for j=1:numel(fields)
                if isfield(m,fields{j}) && ~isempty(m.(fields{j}))
                    parts{end+1}=char(m.(fields{j})); %#ok<AGROW>
                end
            end
            info.Text=strjoin(parts,' | ');
            info.Tooltip=sprintf('%s\n%s\nCaptured: %s', ...
                info.Text,m.sourceName,m.capturedOn);
        end
        popout.Enable=enabled; closeButton.Enable=enabled;
        clearButton.Enable=enabled;
    end
end

function [eligible,reason]=ordinaryQcFigure(source)
    eligible=false; reason='';
    if ~isgraphics(source,'figure'), return; end
    if isappdata(source,'nhpulseFigureRole') && ...
            strcmpi(getappdata(source,'nhpulseFigureRole'),'tool'), return; end
    if strcmp(source.WindowStyle,'modal'), return; end
    callbacks={'WindowButtonDownFcn','WindowButtonMotionFcn','WindowButtonUpFcn', ...
        'WindowKeyPressFcn','WindowKeyReleaseFcn','KeyPressFcn','KeyReleaseFcn', ...
        'WindowScrollWheelFcn','CloseRequestFcn'};
    for i=1:numel(callbacks)
        value=source.(callbacks{i});
        if strcmp(callbacks{i},'CloseRequestFcn') && ...
                (isequal(value,'closereq') || ...
                (isa(value,'function_handle') && strcmp(func2str(value),'closereq')))
            continue;
        end
        if ~isempty(value), return; end
    end
    objects=findall(source);
    controls={'uicontrol','uitable','uibutton','uidropdown','uieditfield', ...
        'uicheckbox','uislider','uitextarea','uitree','uigridlayout','uipanel','uitabgroup'};
    for i=1:numel(objects)
        if isprop(objects(i),'Type') && any(strcmp(objects(i).Type,controls)), return; end
        if isprop(objects(i),'ButtonDownFcn') && ~isempty(objects(i).ButtonDownFcn) && ...
                ~isempty(ancestor(objects(i),'axes')), return; end
    end
    if isempty(findall(source,'Type','axes')), return; end
    eligible=true;
end

function copyPlot(source,target)
    drawnow;
    children=source.Children;
    for i=1:numel(children)
        if ~any(strcmp(children(i).Type,{'axes','legend','colorbar','tiledlayout','uitoolbar','uimenu'})) && ~isFigureTitle(children(i))
            error('nhpulseResultsPanel:UnsupportedGraphics', ...
                'Unsupported plot container: %s.',children(i).Type);
        end
    end
    originals=findall(source,'Type','axes');
    positions=cell(size(originals));
    for i=1:numel(originals)
        positions{i}=normalizedPlotPosition(originals(i),source);
    end
    copies=copyobj(originals,target);
    for i=1:numel(children)
        label=children(i);
        if ~isFigureTitle(label), continue; end
        annotation(target,'textbox',[0.02 0.95 0.96 0.045], ...
            'String',label.String,'EdgeColor','none','HorizontalAlignment','center', ...
            'FontName',label.FontName,'FontSize',label.FontSize, ...
            'FontWeight',label.FontWeight,'Interpreter',label.Interpreter);
    end
    for i=1:numel(copies)
        copies(i).Units='normalized'; copies(i).Position=positions{i};
        if strcmp(copies(i).Type,'axes')
            copies(i).Colormap=originals(i).Colormap;
            copies(i).CLim=originals(i).CLim;
            copies(i).CameraPosition=originals(i).CameraPosition;
            copies(i).CameraTarget=originals(i).CameraTarget;
            copies(i).CameraUpVector=originals(i).CameraUpVector;
            copies(i).CameraViewAngle=originals(i).CameraViewAngle;
        end
    end
    legends=findall(source,'Type','legend');
    for i=1:numel(legends)
        original=legends(i);
        peer=find(originals==original.Axes,1);
        if isempty(peer)
            error('nhpulseResultsPanel:PlotPeerMissing','A QC legend has no copied axes.');
        end
        data=original.PlotChildren_I;
        mapped=gobjects(size(data));
        for j=1:numel(data)
            mapped(j)=copiedPlotObject(data(j),originals(peer),copies(peer));
        end
        leg=legend(copies(peer),mapped,original.String,'AutoUpdate','off');
        leg.Parent=target;
        properties={'FontUnits','FontName','FontSize','FontWeight','FontAngle', ...
            'TextColor','Color','EdgeColor','Box','Interpreter','Orientation', ...
            'NumColumns','ItemTokenSize','Visible','Tag'};
        for j=1:numel(properties)
            name=properties{j};
            if isprop(original,name) && isprop(leg,name), leg.(name)=original.(name); end
        end
        leg.Title.String=original.Title.String;
        leg.Units='normalized'; leg.Position=normalizedPlotPosition(original,source);
    end
    % Recreate colorbars instead of copying listeners owned by a tiled layout.
    % Those listeners can delete a copied colorbar when the source is closed.
    bars=findall(source,'Type','colorbar');
    for i=1:numel(bars)
        original=bars(i);
        peer=find(originals==original.Axes,1);
        if isempty(peer)
            error('nhpulseResultsPanel:PlotPeerMissing','A QC colorbar has no copied axes.');
        end
        position=normalizedPlotPosition(original,source);
        bar=colorbar(copies(peer));
        bar.Parent=target;
        properties={'FontUnits','FontName','FontSize','FontWeight','Color','Box', ...
            'TickDirection','TickLabelInterpreter','Ticks','TickLabels','AxisLocation', ...
            'Direction','Visible','Tag'};
        for j=1:numel(properties)
            name=properties{j};
            if isprop(original,name) && isprop(bar,name), bar.(name)=original.(name); end
        end
        properties={'String','Interpreter','FontUnits','FontName','FontSize','FontWeight','Rotation'};
        for j=1:numel(properties)
            name=properties{j}; bar.Label.(name)=original.Label.(name);
        end
        bar.Units='normalized'; bar.Position=position;
    end
    for i=1:numel(copies)
        copies(i).Units='normalized'; copies(i).Position=positions{i};
    end
    axesList=findall(target,'Type','axes');
    for i=1:numel(axesList)
        ax=axesList(i);
        % Rebuild interactions so the snapshot cannot call a former tool's code.
        objects=findall(ax);
        for j=1:numel(objects)
            if isprop(objects(j),'ButtonDownFcn'), objects(j).ButtonDownFcn=[]; end
            if isprop(objects(j),'UIContextMenu'), objects(j).UIContextMenu=[]; end
        end
        enableDefaultInteractivity(ax);
        axtoolbar(ax,'default');
    end
    objects=findall(source);
    for i=1:numel(objects)
        object=objects(i);
        if ~isprop(object,'Type') || ~isprop(object,'Parent'), continue; end
        if isempty(object.Parent) || ~strcmp(object.Parent.Type,'annotationpane'), continue; end
        kind=object.Type;
        if strcmp(kind,'textboxshape'), kind='textbox'; end
        if strcmp(kind,'ellipseshape'), kind='ellipse'; end
        if strcmp(kind,'rectangleshape'), kind='rectangle'; end
        if strcmp(kind,'doubleendarrow'), kind='doublearrow'; end
        if ~any(strcmp(kind,{'textbox','ellipse','rectangle','line','arrow','doublearrow','textarrow'}))
            error('nhpulseResultsPanel:UnsupportedAnnotation','Unsupported QC annotation: %s.',kind);
        end
        position=hgconvertunits(ancestor(source,'figure'), ...
            object.Position,object.Units,'normalized',source);
        copied=annotation(target,kind,position);
        properties={'String','FontName','FontSize','FontWeight','FontAngle', ...
            'Color','BackgroundColor','EdgeColor','FaceColor','FaceAlpha','LineWidth', ...
            'LineStyle','HorizontalAlignment','VerticalAlignment','Interpreter', ...
            'FitBoxToText','Margin','TextRotation','HeadStyle','HeadLength','HeadWidth'};
        for j=1:numel(properties)
            name=properties{j};
            if isprop(object,name) && isprop(copied,name), copied.(name)=object.(name); end
        end
    end
    layouts=findall(source,'Type','tiledlayout');
    for i=1:numel(layouts)
        labels={'Title','Subtitle'};
        for j=1:numel(labels)
            if ~isprop(layouts(i),labels{j}), continue; end
            label=layouts(i).(labels{j});
            if isempty(label.String), continue; end
            annotation(target,'textbox',[0.02 0.955-(j-1)*0.035 0.96 0.04], ...
                'String',label.String,'EdgeColor','none','HorizontalAlignment','center', ...
                'FontName',label.FontName,'FontSize',label.FontSize, ...
                'FontWeight',label.FontWeight,'Interpreter',label.Interpreter);
        end
    end
end

function tf=isFigureTitle(object)
    tf=isa(object,'matlab.graphics.illustration.subplot.Text') || ...
        (isprop(object,'Type') && any(strcmp(object.Type,{'text','subplottext'})));
end

function position=normalizedPlotPosition(object,source)
    if object.Parent==source
        position=hgconvertunits(ancestor(source,'figure'), ...
            object.Position,object.Units,'normalized',source);
    else
        % Flatten tiled axes at their rendered figure-relative locations.
        pixels=getpixelposition(object,true);
        sizePx=getpixelposition(source);
        origin=[0 0];
        if ~isgraphics(source,'figure')
            parentPixels=getpixelposition(source,true); origin=parentPixels(1:2);
        end
        position=[(pixels(1:2)-origin)./sizePx(3:4),pixels(3:4)./sizePx(3:4)];
    end
end

function copied=copiedPlotObject(object,sourceAxes,targetAxes)
    path=[];
    while object~=sourceAxes
        parent=object.Parent;
        index=find(parent.Children==object,1);
        if isempty(index)
            error('nhpulseResultsPanel:LegendItemMissing','A legend item could not be mapped to its copied plot.');
        end
        path(end+1)=index; %#ok<AGROW>
        object=parent;
    end
    copied=targetAxes;
    for i=numel(path):-1:1
        copied=copied.Children(path(i));
    end
end
