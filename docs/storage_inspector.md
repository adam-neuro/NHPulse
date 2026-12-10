# Project And Storage Inspector

The inspector is the first part of NHPulse's project-management tools. Use it
to understand an existing design before planning a new subject test, changing
a target, or deciding what to preserve. Browsing is read-only. Two explicit
actions are available: change presentation-only names, and create verified
archive/backup snapshots. Neither action renames, moves, deletes, registers,
repairs, or reruns scientific products.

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

Expand **Library > folder > subject > run** to see the dependency hierarchy.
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
new solve; verified restore/relink and branch-from-stage remain future work.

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

## Deliberately Deferred

Runnable design forks, selecting a restart stage, restore/relink, relocation,
physical renaming, and deletion are not implemented here. Those operations need
explicit ownership, cross-project reference checks, and transactional recovery.
Display names and verified snapshot copies do not authorize source cleanup.
