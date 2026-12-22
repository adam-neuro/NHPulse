# Release Notes

## Unreleased

- Add noninteractive EEG wire routing toward a parietal-midline bundle exit,
  with implant/ear/paint/holder avoidance, whole-segment clearance checks, and
  clear launch corridors for cup-holder notches. Save data-only MAT/JSON plans
  and QC previews; reject unsafe directions and register successful plans with
  exclusion/scalp dependencies through an optional service. Add artifact replay
  in the app and optional notch-direction input to the holder placer. Existing
  cap STLs are unchanged; cable guides and full-cap cup integration remain separate.

- Add a separate reinforced 10 mm cup-holder coupon preset with unchanged
  cavity/notch fit, smaller apertures, thicker deck and walls, independent
  aperture/deck parameters, and explicit local notch rotation. Preserve the
  original prototype and keep full-cap cup integration pending fit testing.

- Add a standalone parametric TPE cup-electrode holder and holder-only STL
  coupon, defaulting to nominal 6 mm cups with 10 mm/custom diameters and
  adjustable depth, retention, clearance, and lead notch. Mark dimensions as
  prototype assumptions pending physical fit testing; do not change full-cap
  holder geometry yet.
- Add app/service EEG placement choices for uniform coverage, strict bilateral
  coverage, and a landmark-based 10-20-inspired template. Transform anatomical
  fiducials into the cropped scalp frame, register dependencies, preserve
  exclusions, and report mirror/landmark adjustments. Include midline controls,
  named subsets, and QC label/adjustment overlays. Keep legacy sampler calls
  compatible and distinguish the macaque template from a formal human standard.

- Add `nhpulseRunTests` with explicit fast, graphics, and integration suites,
  per-check timings/logs, JSON/JUnit reports, state restoration, and failure
  propagation. Configure GitHub Actions to run the dependency-light fast suite
  on Linux and Windows with MATLAB R2024a; keep full solver and fabrication
  acceptance testing separate.
- Document preliminary research use and three 2026 conference presentations,
  distinguishing experimental data collection from validation of field predictions.

- Remove internal planning documents and tester scratch notes from the release;
  retain development plans separately and keep public guides focused on usage,
  current limitations, and recorded validation evidence.

- Include a compiled illustrated workflow guide in `docs/`, with synthetic
  captures of prepared-input import and phone-scan preparation/alignment/warping,
  plus stage settings and artifact dependencies. Keep authoring tools/data outside
  the release and explain that screenshots need not match walkthrough outputs exactly.

- Refresh user/application/real-subject guides and the roadmap after reported
  imported-subject completion through manufacturing. Document one-command
  validation logging for real runs and distinguish execution from physical validation.

- Permit integer active-contact counts from two through the selectable candidate
  count, removing obsolete minimum-four and even-count restrictions. Match
  app/growth preflight, and keep heuristic currents net-zero under
  per-channel limits even with unequal polarity group sizes. Test 2/3/5/7 active
  contacts against an unchanged saved lead field and document candidate versus
  active counts.

- Return focus to the real-subject import wizard after file/folder pickers close,
  and start subsequent pickers in the last selected folder.
- Verify requested artifacts and their full ancestor closures without hashing
  unrelated run outputs; retain fresh upstream content verification on every lookup.
- Create phone crop/object/registration/warp and electrical-geometry QC figures
  hidden during app stages until collected into Results tabs.
- Process queued cancellation at phase boundaries and immediately after each
  GetDP channel solve, before launching another channel. Validate active-contact
  counts before solving and document small-montage tests and realistic runtimes.

- Add real-subject GUI import of prepared aligned T1/ROAST labels, optional
  whole-head surface mask, and phone scan, using verified run-local input copies.
- Add app stages for full-head scalp construction, phone scan cropping,
  landmark selection, rigid registration, implant-point exclusion, and scalp warp.
- Rebuild electrical labels from the shared warped scalp and optional titanium
  headpost; require those labels before phone-warped tES layout/modeling.
- Resolve named workflow inputs by artifact key rather than substituting an
  unrelated product of the same type. Save phone registration reports data-only.

- Save data-only report copies recursively across layout, growth, retention,
  manufacturing, fit-check, scalp, and synthetic writers; keep QC imagery as
  separate files and live figure handles only in returned runtime results.
- Keep report loading lightweight without graphics listeners or event-queue
  flushing. Old reports containing serialized figures may reopen them; new
  data-only reports are tested with ordinary LOAD to prevent recurrence.
- Aim crop-plane Ctrl/Alt clicks at the nearest forward intersection with the
  displayed scalp triangles, independent of face winding.
- Choose default quarantine locations outside every indexed root, adapting to
  broader indexed scopes; reject unsafe destinations before reference scanning.

- Scope stale selection to the selected inspector branches; isolate matching
  project/run/artifact IDs across copies. Skip standalone graphics variables
  during report inspection.
- Fix quarantine action-button padding, reuse viewers by canonical library
  path, and add combined multi-entry restore/purge previews with batch preflight
  and explicit restore-conflict checks.

- Add dependency-aware cleanup previews, multi-artifact and stale selection,
  recoverable quarantine, conflict-checked restore, and verified receipt-only
  permanent deletion. Protect shared/external/uncertain files and software.
- Add whole-project quarantine and verified copy-then-quarantine project moves;
  exclude quarantine payloads from active/legacy discovery. Include interruption,
  conflict, shared-reference, purge, move, and GUI regression fixtures.

- Restore saved stimulation targets when reopening the picker; support adding,
  removing, navigating, and inspecting target lists without destructive cancellation.
- Show distinct project nodes and physical folder identifiers in aggregate
  storage libraries, rather than presenting copied subject names as projects.
- Make Velcro retention optional for manufacturing (auto/none/required), while
  continuing to require current layout, scalp, and applicable exclusions.

- Reuse/focus an existing storage inspector from the app menu without resetting
  its library or creating duplicate windows.
- Support native `polyshape` implant keepouts during duplication, and classify
  bundled code (including `inpolyhedron.m`) as shared software rather than data.
- Add a suppressible pre-duplication timing notice and a nonmodal preview with
  prominent blocking reasons. Clarify that the file list is a plan, not an
  already-created copy; blocked actions cannot be enabled by selecting rows.

- Add inspector-to-app navigation by actual project path and stable subject/run/
  artifact IDs, reusing the app window independently of display names.
- Add previewed, verified project duplication: copy known data dependencies,
  relink supported metadata/session paths, regenerate manifest fingerprints,
  preserve numeric arrays and local IDs, and open a separately editable copy.
  Stale sources, callbacks/unsupported objects, and unreadable/oversized metadata
  block publication. No source changes, overwrite, or automatic partial cleanup.
- Scope artifact-ID collision checks to owning project/run namespaces and exclude
  private/partial/archive payloads from workflow discovery. Keep archival backup
  distinct from editable duplication; arbitrary migration and branch-from-stage
  remain future work.

- Add a read-only project/storage inspector, available from the app's Project
  menu or `nhpulseStorageInspector`. Native expandable trees show subject/run
  dependencies and secondary-parent links, with file-reference evidence,
  logical sizes, issues, and downstream impact previews across indexed roots.
- Keep external-directory scanning and destructive lifecycle actions out of this
  version. Legacy outputs remain inventories; unregistered files are not
  classified as safe to remove. Content hashing is opt-in and audit export
  requires a new file outside inspected folders.
- Add small shared-reference, legacy-inventory, read-only, and hidden-GUI
  regression fixtures plus a guide to inspector scope and limitations.
- Add presentation-only display names for project/subject/run/artifact tree
  items, stored independently of scientific IDs, paths and fingerprints.
- Add archive/backup previews, opt-in copying of explicit external references,
  streamed copy/source rechecks, SHA-256 readback, independent reverification,
  and no-overwrite publication. Failure/cancellation retains a clearly marked
  incomplete snapshot; originals are never removed. These are archival folder
  snapshots, not relocated runnable projects or a restore/cleanup operation.

## 0.2.1-alpha

Prepared December 10, 2026 for tag `0.2.1-alpha`. This alpha checkpoints the
integrated synthetic application workflow and fixes since v0.2.0-alpha.

Highlights:

- Guided project/run creation through dual-material STL export, persistent
  per-run settings, tabbed QC, and operation progress/error journals.
- Optional iterative candidate growth with expanded lead-field solves,
  reoptimization, independent round artifacts, and resumable checkpoints.
- Correct ROAST run-tag reuse, saved-coordinate routing, and EEG/tES separation.
- Whole-assembly printer-bed clearance, including tilted electrode holders.
- No-argument, manifest-aware validation logging with saved solve-mode inference.

The maintainer reports completing growth on existing projects through
manufacturing on Windows and macOS. This is upgrade/workflow evidence, not a
complete fresh-install matrix or validation of electrical accuracy or cap fit.
Detailed environment records can be appended with `nhpulseLogValidation`.

### Manifest-Aware Validation Checkpoint

- Allow `nhpulseLogValidation` with no arguments after an app run. Resolve the
  selected run and infer mode from its saved accepted lead field, not UI settings.
- Verify final products and their actual ancestry rather than scripted filenames;
  optional implants and fit checks are not mandatory for GUI projects.
- Preserve explicit context/folder/manifest calls and legacy-script validation.
- Record maintainer-reported existing-project growth completion on Windows/macOS;
  environment records and fresh-install coverage remain separate checks.

### Whole-Assembly Printer-Bed Clearance

- Include electrode holders, rails, supports, and retention extents in the TPE
  lift calculation. Velcro anchors no longer mask lower holder corners.
- Honor the requested holder clearance with one rigid translation of the entire
  assembly, keeping model coordinates and relative TPE geometry unchanged.
- Remove a preflight's print-only lift when using its rails and electrode markers
  for anchor planning, avoiding a second offset on the next build.
- Add a tilted-holder regression covering tES/EEG sites above the bed, lower
  holder corners, high anchors, preserved geometry, and coarse STL export.

### Growth Recovery And ROAST Run Tags

- Return ROAST's actual selected simulation tag directly, including when ROAST
  reuses an earlier equivalent solve. Do not infer success from a request report.
- Require result, options, and mesh products before registering a lead field;
  report the resolved tag in manifest metadata.
- Detect and repair an incomplete pending growth request on retry. Keep completed
  rounds, and reject missing products before entering sparse optimization.
- Add mock-engine actual-tag routing and incomplete-product rejection tests,
  plus recovery coverage for older request-only growth checkpoints.

### Optional Iterative Growth In The App

- Add an optional stage after initial optimization: propose new candidates using
  the existing surrogate/UCB method, solve expanded lead fields, and reoptimize.
- Expose round count, candidates per round, spacing, acquisition mode, and exploration
  weight. Reuse Modeling settings for electrical solves and current constraints.
- Keep per-round artifacts independent, checkpoint each completed phase, and
  resume matching requests without repeating completed solves.
- Resolve final assembly from the montage's candidate-layout parent and check
  lead-field/layout compatibility before reusing a fixed-layout solve.
- Defer candidate-growth QC into Results and add recovery/app workflow tests.

### Fixed-Candidate Optimization And EEG Separation

- Fix EEG assembly inheriting legacy `footprintCvt` placement, which ignored
  3-D tES exclusion spheres and could put EEG sites too close to selected tES
  contacts. Use mesh-aware surface placement and validate final separation.
- Default capMaker-mesh candidate placement to the exclusion-aware surface
  algorithm; keep the legacy ROAST point-cloud route available.
- Distinguish fixed-candidate current/contact optimization from iterative
  candidate growth in the app wording.
- Defer sparse-targeting QC creation into the Results area without a window flash.
- Add a regression covering different selected tES subsets with legacy settings.

### December 9, 2026 App ROAST And QC Fixes

- Route saved candidate coordinates explicitly through the ROAST adapter,
  preprocessing, fingerprinting, and placement. Support fresh app projects and
  dummy-to-real transitions without replacing an unrelated legacy montage.
- Hide candidate/headpost QC before Results collection and support subplot
  titles. Collect completed plots after selector cancellation as well as success.
- Save combined/EEG layouts without live graphics and load older reports as data
  without resurrecting layout windows during retention/manufacturing.
- Add coordinate-dispatch, saved-report isolation, and cancelled-stage QC tests;
  extend synthetic setup and visible-QC manufacturing regression coverage.

### December 9, 2026 Dependency Inventory

- Make the default dependency report non-executing: locate solver files without
  launching them, inspect SPM platform binaries without loading them, and avoid
  a global product inventory or recursive search of `lib` for executables.
- Print progress before each check. Offer explicit native SPM read/write tests
  with `nhpulseCheckDependencies('probeSpmIo',true)` and label untested I/O clearly.
- Add regression sentinels for unexpected subprocess/native execution and
  document macOS retesting after restoring dependency folders.

### December 8, 2026 Application Checkpoint

The earlier December 8 checkpoint established the GUI-only synthetic route
through final manufacturing. The additions below are included in 0.2.1-alpha;
optional app-level growth was added subsequently in the same release cycle.
The scripted walkthrough remains supported for inspection and advanced workflows.

### Guided Workflow And State

- Add guided New Project / New Run setup with generated anatomy, saved workflow
  configuration, optional initial scalp construction, and independent outputs.
- Add execution controls for fit-check generation/replay, starting candidate
  placement, lead-field solving/optimization, final electrode layout, retention,
  and manufacturing. Manufacturing can generate STLs before a manufacturing
  artifact exists; inspection remains a separate action.
- Allow EEG-only designs without tES targets/solves and implant-free designs
  without placeholder implants. Unused stages are marked Not applicable.
- Make headpost traces optional: allow manual placement, a selected trace MAT
  product, or registered-trace initialization. Demo trace generation is limited
  to synthetic runs.
- Persist stage settings/presets and design choices independently per run;
  preserve project-wide navigation and routine-prompt preference. Migrate older
  shared settings once rather than broadcasting them to all runs.
- Preview registered downstream dependencies before stage execution.
- Add an Activity tab with phase messages, elapsed time, cooperative cancellation,
  and per-run data-only operation/error journals. Instrument manufacturing,
  service input/registration phases, and ROAST meshing/individual GetDP solves.

### QC And Interaction

- Add Artifacts/Results workspace tabs and inspectable QC plot tabs with run/
  stage labels, popout, close, and clear actions. Preserve plot data, cameras,
  legends, colorbars, annotations, and tiled-layout placement; replace named
  results on rerun. Selection tools and specialized viewers remain separate.
- Create app-aware QC figures hidden until collection, including saved PLA
  fit-check replay. Reveal unsupported/uncollected QC on scope cleanup rather
  than leaving it inaccessible. Standalone plotting behavior is unchanged.
- Add a persistent checkbox for suppressing routine launch prompts, without
  suppressing errors or stale-input checks. Close the modal before execution.
- Protect the stage list's minimum height and use scrollable settings content
  with fixed Apply/Cancel controls and a usable advanced-options editor.
- Initialize support paths on app startup, offer optional saved MATLAB paths,
  improve startup diagnostics, and restore app focus after tool windows close.
- Fix nonempty implant-reference collection in stage services and handle empty
  implant lists in retention/manufacturing.

### Modeling And Verification

- Expose dummy versus real ROAST modeling explicitly. Reuse compatible current
  lead fields and register successful solves before optimization so retrying
  optimization does not necessarily repeat the solve. Keep new request tags
  separate to avoid dummy/real simulation collisions.
- Add regression checks for optional branches, dialog lifecycle/sizing, session
  restoration, root-only startup, focus callbacks, QC collection/visibility,
  and stage execution. An optional coarse synthetic manufacturing test reaches
  both material STLs through the app controls.
- Update the application/manual/service/API guides, validation instructions,
  and roadmap. The JOSS draft is maintained privately in the development repo.

Dummy workflow and UI tests do not establish electrical accuracy, hardware
safety, or physical fit. This checkpoint does not add a complete fresh-install
or real-ROAST test matrix. Guided real-subject setup,
background execution/automatic recovery inside external solvers, and embedded
interactive tools remain future work. Cancellation waits for safe checkpoints;
it does not terminate external processes or roll back completed files.

## v0.2.0-alpha

Released December 4, 2026. This alpha checkpoints the application/provenance
foundation and the cross-platform walkthrough fixes since v0.1.0-alpha.

### Application And Reproducibility

- Added `nhpulseApp` with project, subject, and run selection, workflow
  navigation, artifact status, and launchers for specialized GUIs.
- Added manifest recording, input fingerprints, dependency tracking,
  stale-artifact checks, and legacy-output discovery/import.
- Added stage service functions that accept explicit project/artifact
  references and operate without a populated MATLAB workspace.
- Added a shared settings editor with presets and advanced engine options.
  Application settings currently apply within the open session.
- Fixed candidate-layout snapshot handling and stale-status feedback during
  iterative growth. Dummy lead-field generation now uses each expanded
  layout's coordinate file rather than the initial candidate file.

### Installation And Interaction

- Expanded dependency discovery, local-path configuration, executable-path
  setup, and macOS quarantine guidance.
- Updated CVX download guidance to GitHub release bundles and iso2mesh
  guidance to platform-specific MATLAB packages. Fixed Windows detection of
  `cgalmesh.exe`.
- Added shared figure launchers that fit new windows to the display while
  leaving subsequent user movement, resizing, and maximizing unrestricted.
- Improved exclusion painting with explicit Paint/Erase modes and right-drag
  rotation, and added drag rotation to headpost placement.
- Made multiline status/help areas scrollable in the placement, crop,
  fiducial, repair, and inspection tools.
- Added visible Done/Accept confirmation in selection windows. Acceptance is
  acknowledged separately from subsequent file saving and processing.

### Manufacturing And Documentation

- Made reinforced Velcro attachment loops the recommended retention workflow;
  printed chin straps remain a legacy option.
- Added loop-slot carving and scalp-facing attachment-pad clearance.
- Added quick PLA/TPE material-transition and curved rail/support coupons,
  plus coordinated local cap crops for targeted test printing.
- Expanded installation, walkthrough, application, API, fabrication, and
  troubleshooting documentation, including the synthetic head/hardware scale
  mismatch, author information, and NIH BRAIN Initiative support.
- Added automated checks for manifests, services, application population,
  figure placement, scrollable panels, acceptance feedback, manufacturing
  coupons, and dummy growth coordinate files.
- Added `nhpulseLogValidation` to verify walkthrough products and append dated
  environment/test records to the validation document.

### Validation And Remaining Work

The maintainer reports completed fresh-install walkthroughs on two Macs and
a Windows machine. The latest Windows walkthrough completed through final
dual-material STL export using dummy lead fields after the reported issues
were fixed. Earlier testing also exercised real ROAST/GetDP solves on macOS;
this does not establish a complete platform/version test matrix. Detailed
machine records can now be captured with `nhpulseLogValidation`.

At the v0.2.0-alpha release, the application was still a partial front end:
the script walkthrough remained the complete public workflow. Persistent
application settings, guided project creation, execution controls for the
remaining stages, long-operation
progress/recovery, and a tabbed results area were planned. See 0.2.1-alpha above
for their subsequent implementation status. Product checks
do not establish scientific accuracy or physical fit. See
[the application guide](docs/application.md) and [validation guide](docs/validation.md).

## v0.1.0-alpha

First public alpha release of NHPulse.

Highlights:

- Bundled a modified ROAST/capMaker research workflow for NHP EEG/tES cap
  design.
- Added synthetic ROAST-ready data generation for public testing.
- Added a documented end-to-end `exampleWalkthrough.m` that reaches fit-check
  and dual-material STL export.
- Added setup helpers for MATLAB path configuration and machine-local paths.
- Added dependency reporting and macOS quarantine helper utilities.
- Added support for optional real ROAST/GetDP lead-field solves on the
  synthetic walkthrough.

Known limitations:

- The public workflow is still script/cell based rather than a comprehensive
  GUI.
- Full real-subject workflows remain active research code and require careful
  QC at each step.
- Automated tests are limited; the synthetic walkthrough plus verification
  helper are the current reviewer-facing validation path.
