function varargout=nhpulsePreviewCleanup(plan,varargin)
% NHPULSEPREVIEWCLEANUP Inspect quarantine/restore/purge decisions before action.
% accepted=nhpulsePreviewCleanup(plan) waits for explicit confirmation/cancel.
% This function never moves/deletes files or changes registrations.
    [varargout{1:nargout}]=nhpulseCleanupPreview(plan,varargin{:});
end
