# Project And Storage Inspector

The read-only inspector is the first part of NHPulse's project-management
tools. Use it to understand an existing design before planning a new subject
test, changing a target, or deciding what to preserve. It does **not** copy,
move, rename, delete, register, repair, or rerun anything.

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
is the only inspector action that writes a file: it requires a new JSON path
outside the audited roots and refuses to overwrite existing or referenced
files. Exported reports contain local paths; review them before sharing.

For development verification, `nhpulseTestStorageInspector` exercises tiny
synthetic file/graph fixtures, shared references, stale-content propagation,
legacy inventory, hidden UI navigation, and no-change assertions. It needs no
ROAST solves or subject data.

## Deliberately Deferred

Branching/copying a design, selecting a restart stage, archiving, relocation,
renaming, backup, and deletion are not implemented here. Those operations need
explicit ownership, cross-project reference checks, and transactional recovery.
This inspector supplies the dependency/storage view on which they can build.
