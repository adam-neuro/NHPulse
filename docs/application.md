# NHPulse Application

Final electrode layout settings include uniform, strict symmetric, and
landmark-based 10-20-inspired EEG placement. Anatomical modes consume saved
Nas/Ini/Lpa/Rpa fiducials; see [EEG Placement Modes](eeg_layouts.md) for frame
handling, exclusions, adjustment limits, and channel labels.

`nhpulseApp` is a thin, manifest-backed front end for reopening an NHPulse
project. It does not reimplement the scientific or manufacturing tools. It
selects explicit artifacts from one run and launches the existing specialized
GUIs through the stable service layer.

## Checkpoint Scope

At the December 8, 2026 development checkpoint, a synthetic project with initial
scalp construction enabled can be taken through final TPE/PLA export using the
app's stage buttons. The maintainer has reported completing this GUI-only
route; automated dummy-workflow and coarse manufacturing checks complement
that observation. This is not a new tagged release or a full solver/OS test
matrix. The scripted walkthrough remains supported. A subsequent maintainer
test reached manufacturing after adding iterative growth to existing projects
on Windows and macOS; this is distinct from a fresh-install acceptance test.
On December 15 the maintainer also reported completing the imported real-subject
route, with ROAST solving and growth, through manufacturing. This establishes
workflow completion, not physical fit or electrical-model accuracy; see
[Validation](validation.md) for recorded evidence and its limits.
After a run completes, `nhpulseLogValidation` uses the selected run without
requiring workspace variables or manually declaring its lead-field mode.

Guided setup supports synthetic projects/runs and import of prepared real-subject
T1/label volumes, an optional head surface mask, and an optional phone scan.
The app exposes scan cropping, paired fiducials, rigid registration, implant-point
exclusion, scalp warping, and reconstruction of the matching electrical labels.
See the [real-subject GUI workflow](real_subject_workflow.md). DICOM conversion,
fresh SPM segmentation, and some advanced exports remain scripted workflows.
ROAST solving can be launched
from the app but runs synchronously. The Activity tab reports phases, elapsed
time, and errors, with cooperative cancellation. Automatic restart/recovery
inside external solvers is not implemented.

From the repository root, `nhpulseApp` can initialize its own support-folder
paths when they are missing. It does not save those changes permanently.
The explicit startup sequence remains:

```matlab
setNHPulsePath;
P = acsPaths();
app = nhpulseApp(P.outputRoot);
```

Use `setNHPulsePath('savePath','ask')` to optionally keep the MATLAB path across
sessions. Path setup failures report the checkout location and the command to
retry. MATLAB must still be able to locate `nhpulseApp.m` itself: launch from
the repository root, or keep that folder on the saved MATLAB path.

After a specialized tool closes, the app returns to the foreground. Accepted
preview windows that remain open stay available for inspection; closing them
returns focus to the app rather than MATLAB's main desktop window.

## Read-Only Project Inspection

Choose **Project > Storage inspector...** to open an independent dependency and
storage explorer for the current project. It groups registered artifacts by
subject/run, displays multi-parent references, and previews downstream impact
without altering project data. Use `nhpulseStorageInspector` directly to browse
legacy outputs or index multiple explicit roots. Unregistered files are not
assumed disposable. Explicit **Display name...** and **Archive / backup...**
actions store presentation-only metadata and make verified new snapshot copies,
respectively. They do not rename scientific files or remove originals. See
[Project And Storage Inspector](storage_inspector.md) for scope, verification,
failure behavior, and the distinction between a backup and a runnable fork.
**Open in app** reuses the main window and selects the requested run/artifact
using stable IDs. **Duplicate project...** copies the whole owning project,
relinks supported reports/session settings and manifest fingerprints, verifies
the copy, and opens it for independent editing. Source files stay unchanged;
unsupported metadata or stale scientific inputs block publication. Partial
copies and archive payloads are excluded from working-project discovery.

## Tabbed QC Results

The main workspace has **Artifacts** and **Results** tabs. After an app stage,
new ordinary QC figures are collected under Results. Each result retains its
axes data, subplot/tiled-layout positions, legends, colorbars, annotations,
and camera view. Standard plot interactions allow inspection, including
orbiting 3D surfaces; these are plot snapshots, not relocated selection tools.

The result header identifies the subject, run, and stage. **Open in window**
creates an independent plot window without removing the tab. **Close result**
removes one tab; **Clear results** clears the session's collected plots. A
rerun replaces a named plot from the same run/stage rather than accumulating
duplicates. Open a plot in a separate window first to keep it for comparison.

Selection tools and viewers with controls or custom input callbacks remain
separate windows. Unsupported plots also remain separate, with a warning if
copying was attempted. An original QC window is deleted only after a complete
copy succeeds. App-aware QC generators create their source figures hidden,
so supported views (including saved PLA fit-check replay) first become visible
in the Results tab. If collection fails or a plot must remain separate, its
window is made visible when the app action finishes. Older plotting routines
that have not adopted the QC factory may still briefly open a window before
collection. Figures already open before the app action are left untouched,
and command-line plotting outside the app is unchanged.

Result tabs are temporary UI state, not new scientific artifacts. They do not
change saved reports, STLs, or manifest fingerprints, and are cleared when a
different project is opened. Different runs within the same project can be
compared using the labeled tabs. After restarting the app, use an artifact's
inspector or saved-result action to regenerate a view. Specialized interactive
inspectors still open separately until their controls are adapted for embedding.

Developers can mark a figure as an external tool explicitly with
`setappdata(fig,'nhpulseFigureRole','tool')`. The reusable
`nhpulseResultsPanel` component exposes `AddFigure`, `CaptureNewFigures`,
`Popout`, and `Clear` for future per-stage viewers.
Use `acsQcFigure` to create noninteractive QC plots that can be deferred by
the app. Keep selection tools on `acsFigure`/`acsUiFigure`. The scoped
`nhpulseDeferQcFigures` guard does not change MATLAB's global figure defaults.

With no argument, `nhpulseApp` uses the configured `P.outputRoot` when it is
available. Ordinary app refreshes validate manifest structure, file existence,
and dependency revisions without rehashing every large artifact. Run
`nhpulseCheckManifest(manifestFile, 'verifyContent', true)` when a full content
integrity check is required, or launch the app with
`nhpulseApp('verifyContent', true)`.

Artifacts that pass the default fast check are labeled `current (unchecked)`
until their contents have been fingerprint-verified. Stage launchers require
fully verified current inputs. If launch-time verification finds a changed
file, the application refreshes the table with the resulting stale dependency
chain.

The project field should point to the folder that contains the `manifests/`
directory and the artifacts referenced by those manifests. Use **Browse** or
type another root and select **Open**.

For the synthetic walkthrough, this is normally
`outputs/syntheticMwe/nhpulseSyntheticDemo` inside the repository, or simply
`cfg.outputDir` while the walkthrough settings are in the workspace:

```matlab
app = nhpulseApp(cfg.outputDir);
```

Relative paths are interpreted from MATLAB's current folder (`pwd`). From the
repository root, `nhpulseApp('outputs/syntheticMwe/nhpulseSyntheticDemo')` is
equivalent to selecting that folder with Browse. A project need not have been
created with the application; existing walkthrough output folders work too.

## Interface

### New Project And New Run

Choose **New project > Synthetic demo** to start with generated synthetic anatomy. Select an
existing parent folder, enter a new project subfolder name, subject ID, and run
name, then choose a workflow preset. **Build initial scalp model** is enabled
by default; **Show QC** controls preview figures. Create generates and registers
the anatomy, tissue labels, workflow configuration, and optional scalp. The app
opens the new project/run and selects Printable crop when the scalp is ready.
Cancel closes the setup dialog without creating files.

Choose **New run** with a synthetic run selected to reuse its verified anatomy
and tissue labels. A new manifest and output directory are created; existing
results and selections are preserved. The optional initial scalp is built into
the new run's output directory. New run currently supports synthetic data.
For prepared real-subject inputs, use **New project > Real subject** or
**Project > Import real subject...**. This creates a separate run with verified
input copies; see the [import and scan workflow](real_subject_workflow.md).

Each synthetic run stores its preset/configuration in
`artifacts/<run-id>/workflowConfig.mat`, registered in the manifest. Inputs and
service outputs also live beneath that run's artifact directory. New projects
require a new or empty folder, and existing run destinations are rejected.
If scalp building fails after anatomy registration, the saved anatomy run can
still be opened; inspect the reported error before retrying that stage.

This initializes a project. No lead-field solve starts during setup; modeling
is launched explicitly from its workflow stage.

When Done accepts a selection, retained preview windows show a green
confirmation banner and an Accepted title. The Done/Accept button is disabled
to acknowledge the action. Acceptance confirms the selection; later file saves
and downstream processing can still report errors separately.

Multiline status and help panels in the specialized GUIs use read-only
scrollable lists, so coordinates, diagnostics, and instructions remain
accessible when windows are reduced. New tools can use `acsScrollableText`
and update its content with `acsSetScrollableText`, which preserves the
scroll position when possible.

NHPulse figures use shared `acsFigure` / `acsUiFigure` launchers. Their
windows are fitted within one monitor at creation, with space for title bars
and taskbars. After opening, users can move, resize, or maximize freely;
selecting an existing figure does not refit it. Docked and maximized windows
remain managed by MATLAB or the operating system. This
does not change MATLAB's global figure defaults. New NHPulse tools should use
these launchers rather than calling `figure` or `uifigure` directly.

- **Subject** filters runs using `manifest.metadata.subjectId`.
- **Run** selects the exact manifest used by every launch action.
- **Stage** shows the workflow in dependency order and reports whether each
  stage is current, partial, stale, missing, or not started.
- **Artifacts** lists registered products for the selected run. Green rows are
  current; amber or red rows require attention.
- **Unregistered outputs** appears as a temporary run when recognizable files
  predate the manifest system. Select one inferred subject and choose
  **Import existing outputs** to create an inventory manifest. Importing does
  not move files or guess unknown parent relationships.
- **Inspect selected** opens an existing specialized inspector when one is
  registered for that artifact type.
- **Open file folder** reveals the selected artifact without changing it.
- **Settings** opens the shared stage-settings editor when the selected stage
  has configurable presets. The button shows the active preset after settings
  have been applied.

Stage launch buttons cover printer-bed cropping, anatomical exclusions, model
fiducials, target selection, headpost placement, fit-check generation/replay,
candidate placement, lead-field generation/optimization, final electrode
layout, Velcro anchor planning, and manufacturing generation/inspection.
Accepted outputs are recorded
immediately. If an upstream decision changes, manifest checks mark dependent
products stale rather than silently treating them as compatible.

Closing or canceling an interactive selection tool leaves its previously
accepted selection unchanged. A canceled tool is reported in the status bar,
not as a failed pipeline stage. Synthetic input preparation can still register
a generated headpost trace before the placement tool opens; that input remains
available if placement is canceled.

For synthetic runs, the Implants launcher prepares a circular headpost trace
from the current printable scalp when needed, using the run's saved demo
configuration. A current trace is reused; an app-generated trace is refreshed
when its scalp/configuration dependency changes. Real-subject runs can use
an observed implant trace or manual placement. A stale observed trace is not silently replaced with
synthetic data.

Stages that create or replace artifacts require current parents. For example,
Velcro anchors cannot safely be regenerated from a combined layout whose
target or scalp dependency is stale. Read-only inspection is different:
existing manufacturing geometry can still be opened from the workflow or the
Artifacts table. The app warns when that geometry is historical, because it
should not be used as a current input until the upstream chain is rebuilt.

### Execution Buttons

Routine stage-launch prompts include **Don't show routine stage-launch
confirmations again for this project**. This preference persists with project
settings. Re-enable it under **Design choices > Settings > Confirm routine
stage launches**. Errors, incompatible/stale-input checks, and confirmations
inside specialized tools are not suppressed.

- **PLA fit check > Generate PLA fit check** builds a sparse scaffold from the
  printable scalp and enabled exclusions, before any electrode layout exists.
  **View saved fit check** replays the exact saved report/mesh without rebuilding
  it. The same inspector is available from the Artifacts table.
- **Candidate layout > Generate candidate layout** places the starting tES
  candidates. Adjust contact count under Settings.
- **Lead field and optimization > Solve and optimize currents** generates a lead field
  and then optimizes currents and selects active contacts from the fixed candidate
  layout for the accepted target. It does not add or move candidates. The default
  `developmentHeuristic` search is approximate, not an exhaustive sparse search.
  Iterative candidate growth has its own optional stage immediately afterward.
  Settings defaults to
  **dummy**, which is only a plumbing test. Select **roast** explicitly for a
  physical simulation; automatic electrode geometry uses `syntheticDemo` for
  synthetic runs. ROAST may take substantial time; solver progress is printed
  in MATLAB's command window. The GUI currently runs these services
  synchronously. The Activity tab reports solver phases; this is not a background job.
  The solved lead field is registered before optimization, so retrying with
  **Recompute output** off can reuse a current lead field of the same mode.
  Interrupted/failed solves are not registered as completed lead fields.
- **Iterative candidate growth (optional) > Grow candidates and reoptimize**
  starts from the initial candidate layout, fits the existing surrogate/UCB
  candidate-selection model, adds scalp sites, solves the expanded candidate
  lead field, and optimizes currents again. The default is two rounds adding
  two candidates each. The active-contact count, current budget, search method,
  electrical electrode geometry, and **dummy/roast** mode come from Modeling
  settings. Candidate count increases; the requested active-contact count does not.
  Skip this stage to use the fixed-candidate result. It is not applicable to
  EEG-only caps. Advanced engine options control candidate spacing and screening.
  Each round has separate files/artifacts. With **Recompute output** off, the
  same request resumes completed layout, lead-field, and optimization checkpoints
  after cancellation/failure, or reuses a completed growth run. Changed settings
  or inputs start a separate history. **Recompute output** starts over explicitly.
  An interrupted external solve must still finish or stop before recovery;
  checkpointing does not resume inside GetDP. Completed growth publishes the
  final candidate layout, lead field, and montage for downstream stages.
  Rebuild final layout, retention, and manufacturing after accepting growth.
  If an older version stopped in sparse optimization with a missing
  `*_roastResult.mat`, update NHPulse and retry growth with **Recompute output**
  off. Pending request-only checkpoints are repaired without deleting the
  project. ROAST may reuse a completed solve under an older tag; the adapter
  now receives that tag directly. If files belonging to an already optimized
  round were deleted, enable **Recompute output** to start a new growth history.
- **Final electrode layout > Build final layout** retains every selected tES
  site and adds the requested EEG contacts. In EEG-only mode the button builds
  recording sites without a montage or solver.
  EEG assembly uses a mesh-aware surface placement mode and checks the final
  tES/EEG distances against the configured exclusion radius. Older layouts can
  carry a legacy 2-D placement mode that ignored those exclusion spheres; rerun
  this stage with **Recompute output** enabled, then regenerate retention and
  manufacturing products. Existing lead fields can be reused if their candidate
  positions and anatomy have not changed.
- **Manufacturing > Generate cap STLs** builds and registers the TPE cap, PLA
  support, and manufacturing report from the current final layout, printable
  scalp and exclusions. Retention is optional: Manufacturing settings default
  to **auto**, using a current plan if available and omitting anchors otherwise.
  Choose **none** to omit anchors explicitly, or **required** to insist on a
  current accepted plan. Stale retention is never reused. No pre-existing manufacturing
  geometry is required. **Inspect saved geometry** remains a separate read-only
  action for an existing design.

The **Stimulation target** stage offers **Inspect saved targets** without changing
the selection. Reopening the picker restores saved targets and starts at the
first one. Use the target dropdown to navigate among them, **Add voxel** to append
the current cursor, **Remove** to delete the selected dropdown entry, or **Clear**
to start over. **Accept targets** saves the revised list; **Cancel** leaves the
saved selection and manifest unchanged. Accepting with an empty list uses the
current cursor as a single target. Multiple targets are passed to optimization.

Each stage checks current manifest parents before generation. New lead-field
requests receive separate simulation tags to avoid collisions between dummy
and real ROAST outputs. Settings are inputs to the next launch, not changes to
already accepted products. Advanced modeling `engineOptions` apply to sparse
optimization; programmatic clients can supply separate `leadFieldOptions`
for lead-field engine options.

## Stage settings

### Optional Workflow Branches

Select **Design choices**, then **Settings**, to choose **combined** tES/EEG
or **eegOnly**, and enable or disable **Include implants**. These choices are
saved independently for each run. EEG-only marks the
stimulation target, candidate tES layout, and electrical optimization stages
**Not applicable**. Under **Final electrode layout**, **Build EEG-only layout**
places the requested number of recording sites over the permitted scalp.
Anatomical and enabled implant exclusions are applied. No brain target,
optimized montage, or lead-field solve is required. The registered final
layout can be used directly by the retention and manufacturing services.

Turning implants off skips headpost placement and ignores implant keepouts in
subsequent app layout/retention launches. It does not delete implant data or
rewrite a previously manufactured cap. Rebuild downstream products when
changing design intent; existing products remain historical products of their
original inputs. Separate runs can retain different workflow choices.

Headpost **Settings > Placement initialization** offers:

- **auto**: use a registered trace, generate the demonstration trace only for
  a synthetic run, or start manually if a real run has no registered trace;
- **manual**: start from a dorsal pose (or the previously accepted pose), then
  position the headpost by eye in the GUI; no trace is required or invented;
- **file**: choose a trace MAT product before placement. Use an existing
  NHPulse registered/projected implant trace, or a MAT variable containing an
  N-by-3 matrix of at least three finite points in `capMakerPrintMm`. Raw
  digitizer/scan coordinates must first be transformed into the scalp frame.

The service equivalents are `nhpulseServicePlaceHeadpost(context, inputs,
config)` with `inputs.source` omitted, and
`nhpulseServiceBuildEegLayout(context, inputs, config)` with explicit anatomy,
segmentation, and scalp artifact references, optional anatomical/implant
exclusions, and `config.nElectrodes`. Implant-free manufacturing passes no
`implantExclusions` to the retention/manufacturing services. Combined tES/EEG
assembly is available from Final electrode layout, the walkthrough, and the
combined-layout service.

The application exposes common decisions first and keeps uncommon engine
arguments in an **Advanced options** JSON object. Settings are resolved in this
order:

1. stage defaults;
2. the selected preset;
3. values edited in the dialog;
4. advanced engine overrides.

The settings form scrolls when needed, preserving usable heights for multiline
text and the advanced JSON editor. Reset, Cancel, and Apply remain in a fixed
footer rather than being squeezed by the settings list.

Accepted stage settings, presets, and design choices persist independently for
each run. The selected subject/run/stage and routine-confirmation preference
remain project-wide. Settings are saved on navigation/change and close.
Reopening or switching runs restores their settings. Editing defaults does not
rewrite accepted artifacts or their manifests. Before execution, the launch
confirmation and Activity log preview registered downstream dependencies that
may need rebuilding if inputs change. This preview does not invalidate files.

Older project-wide settings migrate once to the previously selected run (or
first selected valid run); other runs start with defaults. They are not silently
copied to every run. New Run also starts with defaults rather than inheriting
the last run's settings.

Local state lives in `.nhpulse/app-session.mat` inside the opened project root
and is ignored by Git. Advanced option types are preserved, and manifest
references are stored relative to the project where possible. Saved presets
are validated against current setting definitions when restored. Missing runs
or stages fall back to available choices; invalid stage settings use defaults.
An unreadable/unsupported session file is reported and left untouched. Rename
or remove that file after closing the app to reset its saved state.

To open without reading or writing session state:

```matlab
app = nhpulseApp(projectRoot, 'persistSession', false);
```

Read-only projects remain usable, but failed session writes produce a warning.
With multiple windows on the same project, the last successful save wins.
Programmatic clients can use `app.SetStageSettings(stageKey, config, preset)`
to validate, apply, and save settings through the same path as the editor.

## Operation Feedback And Recovery

Launching a workflow stage selects **Activity** immediately. It shows the stage,
elapsed time, actual phase messages, and a scrollable log. When a phase exposes
a count (for example GetDP electrodes or fusion components), its percentage is
shown for that phase only. No overall percentage or ETA is inferred. MATLAB
may not repaint the elapsed clock while a blocking external process is running.

**Request cancel** records the request and stops at the next reporting
checkpoint. It cannot terminate an external mesher/solver, close a specialized
selection GUI, or undo files already written. Close/cancel a selection tool in
that tool when appropriate. Wait for external calls to return. Completed
registered outputs are retained; refresh and retry the stage to reuse compatible
products according to its existing caching rules. This is not transactional
rollback or automatic resume inside a partially completed solver.

Stage operations save data-only journals under
`.nhpulse/operations/<runId>/`. These include settings JSON, phase timings, and
error identifier/stack text. Hover over the journal label for its path. The
latest journal for the selected run reappears when reopening it. A journal left
as running is displayed as incomplete/possibly running elsewhere, without
changing artifact status. Scientific validity still comes from the manifest,
not the operation journal. Initial project setup has live feedback but no
persistent journal before the project exists. Saved-result inspection is not
currently journaled. Standalone tools retain their normal console behavior.

The same system can be used without the application:

```matlab
definition = nhpulseStageSettings('crop');
cfg = nhpulseResolveStageSettings('crop', ...
    'preset', 'detailed', ...
    'overrides', struct('showFigures', true));

[cfg, selection] = nhpulseEditStageSettings('retention', struct(), ...
    'preset', 'guided');
```

Schemas are explicit rather than inferred from low-level `inputParser`
definitions. Each schema supplies user-facing labels, help, choices, units,
defaults, presets, and the name of the advanced-options structure. Adding a
new stage to the shared editor therefore requires one schema entry without
writing another settings GUI.

Current smoke tests and walkthroughs write manifests automatically. The import
path is primarily for products created by older NHPulse versions. The default
`discoverLegacy='auto'` scans for these files only when the selected project has
no manifests. To inspect a mixed project containing both registered and older
outputs, launch `nhpulseApp(P.outputRoot, 'discoverLegacy', 'always')`.
