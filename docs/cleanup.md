# Cleanup, Quarantine, Restore, And Move

These are explicit storage-inspector actions, not automatic garbage collection.
Start with a backup of valuable projects, add all relevant project roots to the
inspector, and pause computations or other writes before proceeding. Previewing
never moves data. Stale does not mean unwanted or safe to delete.

## Select What To Clean

Open **Project > Storage inspector...** in the application, or run
`nhpulseStorageInspector(projectRoot)`.

- Ctrl/Cmd-click multiple artifact nodes, then choose **Cleanup preview...**.
- **Select all stale** verifies content and selects stale, missing, and invalid
  registrations within the currently selected branch, including the selected
  artifact itself and its dependents. Multiple selected branches are combined.
  Select **Library** explicitly to search all indexed projects. Matching IDs or
  subject names in another project do not expand the selection. It does not
  execute cleanup.
- Select a subject or run to clean its registered artifacts. Upstream inputs
  outside the selection remain. Missing/unregistered companions are not assumed
  owned by that run.
- Select a project node to quarantine its complete folder, including
  unregistered local files. This is intentionally broader than artifact cleanup.
  You cannot clean an entire library by accidentally selecting its top node.

Artifact cleanup includes downstream dependents by default. The preview lists
all affected registrations, a separate **Retained upstream** tab, and how many
descendants were added by dependency closure. The command-line option
`includeDependents=false` blocks a selection
with retained dependents rather than silently breaking their parent references.

## Read The Preview

The preview separates **quarantine**, **keep**, and **missing** file decisions.
Registrations can be removed while their bytes stay in place, for example when
a file is shared with a retained artifact or lies outside its owning project.
Shared files, bundled software, raw-environment references, and uncertain
companions are preserved. Whole-folder quarantine is blocked when known outside
consumers or protected contents require that folder to remain in place.

The cleanup planner performs a deeper metadata-reference scan than the quick
storage audit. Recognized report structures are read with a size limit; large
numeric arrays are skipped. Unsupported/unreadable metadata blocks cleanup
rather than being treated as evidence of no references. Filename similarity
alone is never evidence of ownership. Unregistered companions may remain after
artifact cleanup; whole-project cleanup is the explicit broader option.

Scientific MAT reports should contain data, not live figures. The main layout,
growth, retention, manufacturing, scalp, and synthetic writers recursively strip
graphics/UI handles from the saved copy using `acsDataOnlyReport`; runtime
results can still return live figures, and QC image filenames remain in reports.
Report loading does not install graphics listeners or flush the event queue.
Old reports containing serialized figures may therefore reopen their QC windows.
This legacy behavior is accepted to keep inspection fast; newly written reports
do not contain those handles. Existing files are not silently rewritten: changing
them would invalidate their recorded content fingerprints. As with MATLAB `load`
generally, inspect trusted files only.

Reference coverage is limited to the projects you indexed and recognized stored
paths. No tool can detect references in an unindexed project, an arbitrary
external script, or another computer. Directory references are not recursively
imported or interpreted as ownership. Retained read/unknown directory references
protect their contents; recording an output directory alone does not claim all
files beneath it. The preview cannot establish global
exclusivity. Use backups and index the other projects that may share inputs.

## Quarantine

Check the acknowledgement in the preview, then choose **Quarantine selected**.
Execution rechecks the decisions and file/manifest snapshot. If something changed,
it asks you to generate a new preview instead of silently expanding the operation.

The default library is `.nhpulse-quarantine` beside the first indexed root,
or beside a higher ancestor when necessary to stay outside every indexed root.
The default adapts when a broader folder is indexed. An explicitly supplied
location must also be outside all indexed roots (and cannot contain them);
unsafe destinations are rejected before the expensive reference scan. Entries have
unique IDs and `nhpulse-quarantine-entry.json` recovery receipts. Quarantine
libraries contain a local `.gitignore` to keep payloads/receipts out of
source control; treat them as private subject data, including after purge.
Artifact cleanup preserves exact before/after manifest copies; project cleanup moves
the complete directory. Source moves require a filesystem rename; if the
quarantine is on another filesystem, the operation stops rather than falling
back to an unverified recursive copy/delete.

Receipts and backups are prepared before source changes. Source/payload bytes
are SHA-256 checked. The active manifests lose only the selected registrations;
unselected records are not recomputed or relabeled as current. No active files
are permanently deleted by quarantine. Quarantine libraries and payloads are
excluded from normal project and legacy discovery.

## Restore And Permanent Deletion

Choose **Open quarantine...**, select an entry, then choose:

- **Preview restore...** returns files and exact original registrations. It
  refuses to overwrite newer products, merge into an existing project folder,
  or replace manifests edited since cleanup. Restore such an entry before
  doing further work in its original namespace. Conflicts remain available for
  manual inspection; NHPulse does not guess how to merge scientific histories.
- **Preview permanent delete...** verifies and lists quarantine files. After
  confirming the preview, type `DELETE`. Only receipt-listed files inside the
  entry are deleted. Original/active paths are never purge targets. Unlisted
  files or changed checksums block the operation. The receipt remains as a
  tombstone; empty payload directories may remain.

Ctrl/Cmd-click or drag-select multiple rows to **bulk restore or bulk purge**.
One combined preview lists the full selection, and one `DELETE` confirmation
applies to the purge batch. Every entry is preflighted before the first change;
one blocked entry blocks the batch. If an unexpected failure occurs during
execution, completed entries remain completed, the batch stops, and the table
reloads the actual receipt states. It is not a filesystem-wide transaction.
Entries already restored/purged are explicitly skipped for that same action.
Consecutive cleanups of the same run are ordered newest-first when their exact
manifest before/after hashes form a reversible chain. Conflicting file/folder
versions or unrelated manifest edits block the batch; it does not guess how to
merge histories.

Reopening a quarantine library focuses its existing viewer and preserves its
selection. Different libraries can have separate windows. Use **Refresh** to
reload newly created entries in an already-open viewer.

An interrupted quarantine is marked incomplete; use Restore to recover before
purging. Interrupted restore/purge operations can be retried. The receipts are
local recovery records, not authenticated evidence against malicious tampering.
Do not execute lifecycle actions on untrusted receipt files.

Refresh the main application and storage inspector after a lifecycle operation.
The quarantine manager is independent; restoring a project makes its old path
available again but does not automatically navigate the main app to it.

## Move A Project

**Move project...** previews both a verified duplicate and cleanup of its source.
The destination must be new. Duplication relinks supported paths, preserves
numeric data, and verifies the destination before source quarantine is attempted.
The original is quarantined, not permanently deleted. If copying fails, the
original is unchanged. If source cleanup fails after a successful copy, the
verified destination is retained and the result reports the incomplete move.
Inspect the receipt before retrying. Shared-source constraints still apply.

## Command Line

```matlab
audit = nhpulseAuditStorage({projectA, projectB}, ...
    'verifyContent', true, 'verbose', false);
plan = nhpulsePlanCleanup(audit, 'scope', 'stale');
if nhpulsePreviewCleanup(plan)
    saved = nhpulseQuarantine(plan, 'confirm', true);
end

% Individual artifacts: indices into audit.artifacts, not IDs from another scan.
plan = nhpulsePlanCleanup(audit, 'scope', 'artifacts', 'indices', [3 5]);
% Whole projects: explicit folders, including unregistered contents.
plan = nhpulsePlanCleanup(audit, 'scope', 'projects', ...
    'projectRoots', {projectA});

review = nhpulsePlanQuarantineAction(saved.folder, 'restore');
if nhpulsePreviewCleanup(review)
    nhpulseRestoreQuarantine(saved.folder, 'confirm', true);
end
% Purge is separate, irreversible, and also requires the exact DELETE token.
review = nhpulsePlanQuarantineAction(saved.folder, 'purge');
if nhpulsePreviewCleanup(review)
    nhpulsePurgeQuarantine(saved.folder, ...
        'confirm', true, 'confirmationText', 'DELETE');
end

move = nhpulsePlanProjectMove(audit, projectA, newDestination);
% Inspect move.duplicate and move.cleanup before explicitly executing:
result = nhpulseMoveProject(move, 'confirm', true);

% Review and execute a multi-entry action without a populated workspace:
batch = nhpulsePlanQuarantineBatch({firstEntry, secondEntry}, 'restore');
if nhpulsePreviewCleanup(batch)
    result = nhpulseExecuteQuarantineBatch(batch, 'confirm', true);
end
% For a purge batch also pass 'confirmationText', 'DELETE'.
```

`nhpulseTestCleanup` uses isolated temporary fixtures to exercise shared inputs,
dependency closure, stale selection, recovery, restore conflicts, unlisted-file
protection, whole projects, discovery exclusions, moves, and hidden GUI previews.
It never cleans the user's subject outputs.
