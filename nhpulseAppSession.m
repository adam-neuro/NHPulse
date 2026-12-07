function session = nhpulseAppSession(action, projectRoot, varargin)
% NHPULSEAPPSESSION Load/save local project UI state, independent of artifacts.
% Versioned MAT storage preserves advanced-option types across MATLAB sessions.
    file = fullfile(char(projectRoot), '.nhpulse', 'app-session.mat');
    session = struct('schemaVersion',1,'selection',struct(), ...
        'stageConfigs',struct(),'stagePresets',struct());
    switch action
        case 'load'
            if ~isfile(file), return; end
            S = load(file,'session');
            if ~isfield(S,'session') || ~isstruct(S.session) || ...
                    ~isscalar(S.session) || ~isfield(S.session,'schemaVersion') || ...
                    ~isequal(S.session.schemaVersion,1)
                error('nhpulseAppSession:InvalidState', ...
                    'Unsupported or damaged application session: %s',file);
            end
            fields = {'selection','stageConfigs','stagePresets'};
            for i=1:numel(fields)
                key=fields{i};
                if isfield(S.session,key) && isstruct(S.session.(key)) && ...
                        isscalar(S.session.(key))
                    session.(key)=S.session.(key);
                end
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

function removeTemporary(file)
    if isfile(file), delete(file); end
end
