function session = nhpulseAppSession(action, projectRoot, varargin)
% NHPULSEAPPSESSION Load/save local project UI state, independent of artifacts.
% Versioned MAT storage preserves advanced-option types across MATLAB sessions.
    file = fullfile(char(projectRoot), '.nhpulse', 'app-session.mat');
    session = struct('schemaVersion',2,'selection',struct(), ...
        'stageConfigs',struct(),'stagePresets',struct(), ...
        'runSettings',emptyRunSettings(),'preferences',struct(), ...
        'legacySettings',struct());
    switch action
        case 'load'
            if ~isfile(file), return; end
            S = load(file,'session');
            if ~isfield(S,'session') || ~isstruct(S.session) || ...
                    ~isscalar(S.session) || ~isfield(S.session,'schemaVersion') || ...
                    ~isnumeric(S.session.schemaVersion) || ~isscalar(S.session.schemaVersion) || ...
                    ~ismember(S.session.schemaVersion,[1 2])
                error('nhpulseAppSession:InvalidState', ...
                    'Unsupported or damaged application session: %s',file);
            end
            fields = {'selection','stageConfigs','stagePresets','preferences','legacySettings'};
            for i=1:numel(fields)
                key=fields{i};
                if isfield(S.session,key) && isstruct(S.session.(key)) && ...
                        isscalar(S.session.(key))
                    session.(key)=S.session.(key);
                end
            end
            if isequal(S.session.schemaVersion,1)
                session.legacySettings=struct('stageConfigs',session.stageConfigs, ...
                    'stagePresets',session.stagePresets);
            elseif isfield(S.session,'runSettings')
                session.runSettings=validateRunSettings(S.session.runSettings);
            end
            choices = {'subject','runId','manifestFile','workflowKey'};
            for i=1:numel(choices)
                key=choices{i};
                if ~isfield(session.selection,key), continue; end
                value = session.selection.(key);
                if (ischar(value) && (isrow(value) || isempty(value))) || ...
                        (isstring(value) && isscalar(value))
                    session.selection.(key)=char(value);
                else
                    session.selection=rmfield(session.selection,key);
                end
            end
        case 'save'
            input = varargin{1};
            session.selection = input.selection;
            session.stageConfigs = input.stageConfigs;
            session.stagePresets = input.stagePresets;
            if isfield(input,'runSettings'), session.runSettings=validateRunSettings(input.runSettings); end
            if isfield(input,'preferences'), session.preferences=input.preferences; end
            if isfield(input,'legacySettings'), session.legacySettings=input.legacySettings; end
            session.savedAt = char(datetime('now'));
            folder = fileparts(file);
            if ~isfolder(folder), mkdir(folder); end
            temporary = [tempname(folder) '.mat'];
            cleanup = onCleanup(@() removeTemporary(temporary));
            save(temporary,'session','-v7');
            [ok,message] = movefile(temporary,file,'f');
            if ~ok, error('nhpulseAppSession:SaveFailed','%s',message); end
        otherwise
            error('nhpulseAppSession:UnknownAction','Unknown action: %s',action);
    end
end

function entries=emptyRunSettings()
    entries=struct('runId',{},'manifestFile',{},'stageConfigs',{},'stagePresets',{});
end

function entries=validateRunSettings(value)
    entries=emptyRunSettings();
    if isempty(value), return; end
    required={'runId','manifestFile','stageConfigs','stagePresets'};
    if ~isstruct(value) || ~all(isfield(value,required))
        error('nhpulseAppSession:InvalidState','Invalid per-run settings records.');
    end
    for i=1:numel(value)
        item=value(i);
        if ~((ischar(item.runId) || isstring(item.runId)) && ...
                (ischar(item.manifestFile) || isstring(item.manifestFile)) && ...
                isstruct(item.stageConfigs) && isscalar(item.stageConfigs) && ...
                isstruct(item.stagePresets) && isscalar(item.stagePresets))
            error('nhpulseAppSession:InvalidState','Invalid settings record for run %d.',i);
        end
        entries(end+1)=struct('runId',char(item.runId),'manifestFile',char(item.manifestFile), ...
            'stageConfigs',item.stageConfigs,'stagePresets',item.stagePresets); %#ok<AGROW>
    end
end

function removeTemporary(file)
    if isfile(file), delete(file); end
end
