# Project And Storage Inspector

The inspector is the first part of NHPulse's project-management tools. Use it
to understand an existing design before planning a new subject test, changing
a target, or deciding what to preserve. Browsing is read-only. Explicit actions
change presentation-only names, create verified archive/backup snapshots,
navigate to the main app, or create editable project duplicates. These actions
do not rename, move, delete, or recompute original scientific files. Separate
explicit cleanup/move actions now offer previewed quarantine and recovery;
permanent deletion is restricted to a separately confirmed quarantine purge.
**Open in app** navigates to the actual owning project; **Duplicate project...**
creates a separately editable copy with relinked metadata. These actions do not
interpret display names as folder names.

## Open Existing Outputs

From the release repository in MATLAB:

```matlab
setNHPulsePath;
inspector = nhpulseStorageInspector('C:\path\to\existing\outputs');
```

With no argument, `nhpulseStorageInspector` opens a folder picker. In the main
application, choose **Project > Storage inspector...** to inspect the currently
opened project folder. No selected run or populated MATLAB workspace is needed.

Select a project folder to inspect one project, or an output folder containing
several projects to see their registered runs together. **Add root** adds another
explicit folder to the library without relocating its data. The command-line
equivalent is:

```matlab
inspector = nhpulseStorageInspector({firstProjectRoot, secondProjectRoot});
```

Adding both folders lets the inspector recognize when different runs refer to
the same canonical file path, including a shared external MRI. It cannot know
about references from projects that were not indexed.

## Read The Tree

Expand **Library > folder > project > subject > run** to see the dependency hierarchy.
When the selected folder is itself a project, there is no extra project level.
Projects beneath a shared output folder are grouped separately; each project
label includes its physical folder name when different from its display name.
Duplicates retain their subject/run labels but have independent project names.
Artifact icons distinguish anatomical volumes, geometry, layouts, modeling
products, and exclusions. Each artifact shows its recorded label and checked
status. Growth intermediates have readable round/product labels rather than
their internal identifiers.

Dependencies form a graph, not always a tree: a cap may depend on a layout,
scalp, crop plane, exclusions, and a retention plan. An artifact appears under
one primary parent (the latest-stage input). Additional parents contain
**Reference:** leaves pointing to that same artifact. These leaves are not
extra copies. **Go to tree item** selects its primary entry. All recorded
parents and direct dependents remain available in **Dependencies** regardless
of where the item is displayed.

Subjects are taken from run metadata when present; otherwise the run identifier
is used. The inspector does not guess subject identity from filenames.

## Open In The Main App

Select a folder, subject, run, or artifact and choose **Open in app**, also
available in the context menu. The action uses the stored path and stable IDs,
not the displayed label. A selected run/artifact opens its owning project and
selects that run; an artifact is selected in the Artifacts table. A subject
selection filters by its original subject ID. A folder selection opens that
folder, which can be an aggregate library of projects or legacy outputs.

When launched from the main app, the inspector reuses that app window. A
standalone inspector reuses the sole open app, or creates a window if none (or
several) are open. The inspector remains available for further navigation.
Closing the main app intentionally leaves the inspector available; **Open in app**
can reopen an application window. Choosing **Project > Storage inspector...** again focuses the existing inspector
instead of creating another window or resetting its selection/library.
Active work must finish or be canceled before the main app switches projects.
The toolbar's **Scan** button only changes the inspector's indexed folder;
**Open in app** is the separate navigation action.

Archives and `.partial-<id>` copies are not working projects. Their files can
be inventoried, but they cannot be opened or duplicated as active projects.
Discovery also excludes partial copies and private linked-data manifests so
an incomplete copy cannot accidentally resolve to the original workflow.

## Inspect A Selection

- **Storage:** associated paths, category, logical size, inside/external
  location, relationship evidence, and count of known artifact references.
  Select a row for its full path and evidence; use **Copy path** or
  **Reveal in folder** to locate it.
- **Dependencies:** immediate inputs and dependents. Select a row to navigate
  to that artifact.
- **Impact preview:** upstream references retained separately from products
  affected by a change to the selected artifact. A shared primary file also
  includes its other indexed consumers. This is a dependency preview, not a
  cleanup plan or authorization to remove anything.
- **Issues:** missing files, stale/invalid registrations, unreadable reports,
  and gaps in audit coverage. Unknown artifact types receive the manifest
  system's generic checks and can still appear in the tree.

Selecting a run, subject, or library shows its combined reference footprint.
Selecting an artifact focuses on that product and its dependency branch.

## Change Display Names

Select a project folder, subject, run, or artifact in the **tree**, then choose
**Display name...** (also in its context menu). Enter a single-line label, or
clear the field to restore the original name. A reference leaf renames the same
underlying artifact as its primary tree entry.

Names persist in `<projectRoot>/.nhpulse/display-names.json`, separately from
scientific manifests and products. Stable subject/run/artifact IDs, filenames,
tags, dependency links, and content fingerprints are unchanged. Renaming a
subject label does not merge subjects or change which animal a run belongs to.
Overrides are scoped to their owning project, not globally to matching IDs.
An indexed aggregate folder can also have its own project display name.

The inspector reloads these names on refresh/reopen. Refresh the main app to see
the corresponding project title, subject/run selectors and artifact table
labels there; selector values remain the original stable IDs. Name changes are rejected
if another editor changed the metadata since the dialog opened. A short-lived
lock protects writes; if MATLAB crashes during an edit, confirm no editor is
active before removing an abandoned `.nhpulse/display-names.lock` directory.
Malformed name metadata is reported as an issue, with original labels retained.

The command-line interface uses the same metadata:

```matlab
nhpulseDisplayNames('set', projectRoot, 'project', 'project', 'Pilot cap project');
nhpulseDisplayNames('set', projectRoot, 'run', runId, 'Poster cap');
nhpulseDisplayNames('set', projectRoot, 'artifact', ...
    [runId ':' artifactId], 'Accepted printable scalp');
nhpulseDisplayNames('set', projectRoot, 'run', runId, ''); % restore default
```

## Verified Archive / Backup

Select a tree item and choose **Archive / backup...**. Choose an existing
destination parent outside **all** inspected folders, then enter a new snapshot
folder name. Keep subject-data backups outside public source repositories;
the picker starts in your home folder rather than the code checkout.
Review **Included files**, **Omitted references**, byte totals,
scope, and warnings before choosing **Create verified backup**. Canceling the
preview writes nothing. The preview closes before copying begins.
The GUI refreshes the inventory before building the preview. Select a table
row to read its full source/stored path in the selectable detail area.

Selection controls what is copied:

| Tree selection | Snapshot scope |
| --- | --- |
| Library | Inventoried files in all explicitly indexed roots, plus selected known references |
| Project folder | Inventoried files under that selected root, plus its selected known references |
| Subject / run | Registered products for those runs and their associated known files |
| Artifact / reference leaf | That product and its recorded upstream ancestors, not all descendants |

Source manifests and existing display-name/application-session metadata are
included where known. Folder backups require **Folder inventory** and a complete
bounded scan. `.git`, `lib`, `node_modules`, and `.svn` remain excluded; this is
an output-data snapshot, not a backup of every filesystem entry or installed
dependency. Missing included files block backup until the preview is rebuilt
with resolved paths. Stale scientific products may be preserved, but their
status remains a warning rather than becoming validated by copying.

**Include explicitly referenced external files** is off by default. Enable it
to include known external inputs, such as a shared MRI. This may copy large or
cloud-managed files and consumes real storage: the backup does not use hard
links. External directories are never recursively searched. Unknown references
inside arbitrary legacy MAT reports are not discovered by this option. Omitted
external references are recorded in the receipt; verification does not imply
that an incomplete selection is a self-contained project.
If the individually selected product itself is external, backup is blocked
until external-file inclusion is enabled.

### Verification And Failure Behavior

The snapshot is assembled in a new sibling folder with a `.partial-<id>` suffix.
Files are streamed in chunks with progress and cooperative cancellation. Each
copy receives a SHA-256 checksum; the source is read again to detect changes
during copying. All destination files are then read back and checked against
their expected sizes/checksums. Source metadata is rechecked before completion.
Only a successful snapshot is published at the requested final folder name.
Existing destinations are never merged with or overwritten.
The `.partial-<id>` suffix is reserved: a staging folder is never accepted as
a completed snapshot, including after interruption near the final rename.

Keep workflow writes paused while backing up. These sequential checks detect
ordinary changes; they are not a filesystem-wide atomic snapshot. Verification
also does not prove authenticity, scientific validity, durability of a storage
device, or that cloud-managed source data are permanently available.
The copied file list is fixed at preview time; files added afterward are not
automatically discovered or added. The receipt records inventory/planning times.

On failure or cancellation, originals remain in place and the final destination
is not published. The error identifies the retained partial folder. Its
`nhpulse-backup.json` receipt is marked **incomplete**, with a failure message.
There is no automatic partial-folder deletion or resume yet; inspect it before
removing it manually. A new attempt uses a new staging folder.

### Receipt And Reverification

Each completed snapshot contains `nhpulse-backup.json`, including original and
stored paths, sizes, SHA-256 hashes, omissions, scope, and warnings. In-scope files
use `data/<root-number>/...`; external files use separate hashed-folder buckets.
Each canonical source path is copied once within a snapshot. Receipts contain
local paths and possibly sensitive subject references; review before sharing.

Reverify using only the snapshot, without reading the original project:

```matlab
verification = nhpulseVerifyBackup('D:\backups\cap-snapshot');
assert(verification.passed);
```

For scripted use, planning is read-only and execution is explicit:

```matlab
audit = nhpulseAuditStorage(projectRoot);
plan = nhpulsePlanBackup(audit, 'D:\backups\cap-snapshot', ...
    'scope', 'runs', 'indices', 1, 'includeExternal', true);
disp(plan.files);
disp(plan.excluded);
backup = nhpulseCreateBackup(plan);
verification = nhpulseVerifyBackup(backup.folder);
```

**This is an archival copy, not a runnable project fork or relocation.** Reports
and manifests are copied byte-for-byte and retain original internal paths. A
product-level snapshot retains whole source manifests as evidence, which can
refer to unselected products. Reopening a copied manifest in the app can still
resolve to original files. Do not use a backup as the working directory for a
new solve. Use **Duplicate project...** for a separately editable working copy.

## Duplicate A Working Project

Select a folder or an item in a project, then choose **Duplicate project...**.
For a selected subject, run, or artifact this copies its **whole owning project**,
not just that branch. Branch-from-stage is not implemented yet.

Choose a new folder and a display name. A sibling of the source project is
allowed, including inside an indexed library; a destination inside the source
project or an existing destination is rejected. The preview shows file paths,
estimated bytes, runs, shared references, directory handling, and blockers.
Choose **Duplicate and open** to copy, verify, publish, add the copy to the
inspector, and open it in the main app. The preview closes before execution;
progress and **Stop** remain in the inspector.

Before tracing dependencies, a timing notice explains that planning and copying
can take several minutes. **Don't show this... again** suppresses that routine
notice for the current MATLAB user, not errors or the final preview. Reset it
with `setpref('NHPulse','confirmProjectDuplication',true)`.

The preview is **nonmodal**: other app windows remain accessible. It says
**Files to copy**, because planning has not written a copy yet. If duplication
is blocked, a red status line and the initially selected **Blocking issues** tab
show the reasons in a scrollable, selectable area. File selection does not
enable a blocked action. Cancel, resolve the listed issue(s), and request a new
preview. Source changes while reviewing may require replanning before copying.

Duplication differs intentionally from archival backup:

- Source files are copied and SHA-256-checked before modifications. The original
  project and external source files are never rewritten.
- Saved MATLAB structures/cells/strings/tables, JSON, and supported engine text
  files have project paths relinked to the destination. Session settings and
  display names are retained; the new project gets the requested display name.
- Numeric top-level MAT arrays and triangulations are not loaded merely to
  rewrite unrelated metadata. Lead-field arrays and surface coordinates are
  preserved. Serialized graphics are removed, not revived as active tools.
- Native `polyshape` keepout geometry, including implant footprint polygons and
  holes, is retained unchanged. Bundled software references such as
  `inpolyhedron.m` remain shared code dependencies, not copied subject data.
- Known external file dependencies, including MRI volumes, are copied into
  private `.nhpulse/linked-data/` folders with directory relationships preserved.
  ROAST therefore writes next to a copied MRI, not the source MRI. Additional
  file references found while reading supported metadata are included.
- External directories are **not** recursively imported. Only explicitly known
  files are copied. Directory references are redirected inside the duplicate;
  missing optional files are not recovered, and unregistered solver caches may
  need regeneration. Software/dependency paths and raw `dicomDir` inputs remain
  shared references explicitly listed in the preview.
- Nested archive/partial payloads are excluded from the working copy rather
  than relinked as if they were active reports. Presentation-only labels and
  inert lineage records are not interpreted as data paths.
- Manifests are relinked and their fingerprints/parent revision references are
  regenerated for the relocated reports. IDs are retained in the new project's
  namespace. Original lineage is recorded separately, not used as output paths.
- Registered sources must be current under full content verification. Stale or
  invalid scientific artifacts block publication; duplication does not bless
  inconsistent saved results. Legacy projects remain unregistered rather than
  acquiring an invented dependency graph.

Unsupported objects/callbacks, unreadable metadata, missing registered files,
and metadata variables above the default 128 MiB inspection limit block the
operation. The command-line limit can be raised when sufficient memory is
available. Foreign-machine data paths require resolving on the current machine
first; this is not an automatic cross-machine migration tool. Arbitrary user
scripts/opaque formats are not a general relocation contract: inspect the copy
before running custom code outside NHPulse's services.
External workflow manifests and JSON-only manifests are blockers: choose a
common owning project folder or restore the expected MAT/JSON manifest pair.

As with backup, pause workflow writes. Work happens under `.partial-<id>` and is
published without overwriting existing folders only after copied bytes and
relocated manifests pass checks. Cancellation/failure leaves an incomplete
copy with a diagnostic receipt. No source cleanup or automatic partial deletion
occurs. Completed copies contain `.nhpulse/duplication.json` with source lineage
and creation-time file checksums; these are a creation checkpoint, not a live
checksum expectation after you intentionally edit the new project.

```matlab
plan = nhpulsePlanProjectDuplicate(sourceProjectRoot, newProjectRoot, ...
    'displayName', 'Second stimulation target');
disp(plan.blockedReasons);
disp(plan.files);
copy = nhpulseDuplicateProject(plan);
nhpulseApp(copy.projectRoot);
```

`nhpulseTestProjectDuplication` tests independent editable paths, copied external
MRI input, numerical-array preservation, current manifests, session/name replay,
namespace separation, cancellation, unsupported callbacks, and app navigation.

## Scope, Speed, And Evidence

**Folder inventory** includes files not associated with a registration under
the chosen roots. It excludes `.git`, `lib`, `node_modules`, and `.svn`, does
not descend into directories resolving outside those roots, and has file and
directory limits. A limit produces a **partial inventory** warning. Turn this
option off for manifest discovery and registered/reference files only; the
selected roots are still searched for manifests. **Stop** cooperatively
cancels scanning at progress checkpoints and retains the previous snapshot.

External directories, including Box or other cloud folders, are never searched.
Referenced external files receive existence/size checks, not a directory scan.
Cloud availability and hydration are not established by the audit.

The default check validates existence and recorded dependency revisions without
rehashing large scientific files. **Verify content**, followed by **Refresh**,
also recomputes artifact fingerprints using their recorded algorithm. SHA-256
reads the file and may be slow or hydrate cloud-managed data; metadata-mode
fingerprints check size/time rather than file contents. This does not rerun
scientific or geometry validation.

File associations have deliberately different confidence levels:

| Relationship | Evidence |
| --- | --- |
| Registered product | Primary path in a run manifest |
| Referenced input / companion | Explicit path in a recognized, small lead-field request report |
| Possible companion | Existing manufacturing file matching a known naming convention |
| Control metadata | Manifest/sidecar or application-state file |
| Unregistered | Found in the selected folders but not associated by those methods |

Only recognized lead-field reports up to 8 MiB are opened for companion paths.
Large lead-field arrays, meshes, and arbitrary MAT reports are not loaded for
inspection. External reports are not opened. Companion coverage is therefore
incomplete by design. The audit reports paths; it does not prove file ownership.
An unregistered or apparently unshared file is **not** a deletion candidate.

Sizes count each canonical path once. They are logical file sizes, not physical
disk allocation, cloud storage usage, or hard-link deduplication estimates.

### Older Designs Without Manifests

Legacy output folders still show their inventoried files and sizes under
**Other inventoried files**. They do not acquire an invented hierarchy. A
no-manifests message distinguishes this from an empty or verified project.
The inspector does not adopt those files or rewrite old reports. Existing
artifact import/service tools remain separate, explicit operations.

## Machine-Readable Audit

The backend is available independently of the GUI:

```matlab
audit = nhpulseAuditStorage(projectRoot, 'verbose', true);
impact = nhpulseStorageImpact(audit, 1); % index into audit.artifacts

% A more bounded scan, without companion report reads:
audit = nhpulseAuditStorage(projectRoot, ...
    'inventoryFiles', false, 'readCompanions', false, ...
    'maxFiles', 50000, 'maxDirectories', 10000);
```

The returned audit contains roots, runs, artifacts, file references, issues,
coverage limits, and size totals. It is an in-memory snapshot. **Export audit**
requires a new JSON path
outside the audited roots and refuses to overwrite existing or referenced
files. Exported reports contain local paths; review them before sharing.

For development verification, `nhpulseTestStorageInspector` exercises tiny
synthetic file/graph fixtures, shared references, stale-content propagation,
legacy inventory, hidden UI navigation, and no-change assertions. It needs no
ROAST solves or subject data. `nhpulseTestStorageManagement` additionally checks
display-name persistence without fingerprint changes, snapshot verification,
corruption/path-traversal rejection, changed-source checks, cancellation,
destination conflicts, and hidden-GUI preview/actions.

## Cleanup And Move

Multi-select artifacts or choose **Select all stale**, then **Cleanup preview...**.
Stale selection is restricted to the selected branch(es), including their root
items; select Library explicitly to include all indexed projects.
Select a project node for complete-folder quarantine. **Open quarantine...**
provides separate restore and permanent-deletion previews. **Move project...**
combines verified duplication with recoverable source quarantine. All mutations
require explicit confirmation; browsing and selection remain read-only.

See [Cleanup And Quarantine](cleanup.md) for scope, shared-file protection,
recovery, command-line APIs, and important reference-coverage limitations.
Branch-from-stage, physical renaming, and restoring archival backups as runnable
projects remain separate future work.
