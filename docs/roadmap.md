# NHPulse Roadmap

Updated December 15, 2026, including unreleased work after 0.2.1-alpha.
This records capabilities and priorities, not promised release dates. NHPulse
remains research-software alpha.

## Current Baseline

- Public synthetic walkthrough from generated anatomy to a combined EEG/tES
  layout and dual-material cap STLs, with dummy and real ROAST lead-field modes.
- Maintainer-reported fresh-install walkthrough completion on two Macs and
  Windows; the latest Windows completion used dummy lead fields.
- Printed subject-specific caps using the reinforced Velcro-loop design.
- Manifest/dependency tracking, explicit stage services, a thin application
  shell, and shared stage settings/presets.
- GUI-only synthetic project creation through final STL export, reported
  completed by the maintainer, with persistent project state and stage controls.
- Optional EEG-only/implant-free workflows and trace-free headpost placement.
- Prepared real-subject input import and GUI scan crop, landmarks, registration,
  warp, and matching electrical-label generation. On December 15 the maintainer
  reported completing the imported real-subject route, including ROAST solves
  and iterative growth, through manufacturing. A machine-recorded validation
  entry and inspection of the resulting products remain separate evidence.
- Optional app candidate growth with per-round solves, optimization, and recovery
  checkpoints; maintainer-reported existing-project completion on Windows/macOS.
- Manifest-aware no-argument validation logging, including saved-mode inference
  and optional-branch handling.
- Tabbed QC snapshots, hidden QC creation, and separate selection tools.
- Read-only project/storage inspection with native dependency trees, shared
  references, bounded inventory, and change-impact previews (unreleased).
- Presentation-only display names and verified archive/backup snapshots with
  explicit scope/external references, cancellation, and independent SHA-256
  reverification (unreleased).
- Inspector-to-app navigation and verified editable project duplication with
  relinked metadata, copied known external inputs, preserved names/settings,
  and protected project/run ID namespaces (unreleased).
- Previewed artifact/run/project cleanup, stale multi-selection, recoverable
  quarantine, conflict-checked restore, receipt-only purge, and verified
  copy-then-quarantine project moves (unreleased; temporary-fixture tests,
  pending maintainer cross-platform testing on representative projects).
- Setup/dependency helpers, user and fabrication documentation, printer-test
  utilities, automated checks, and a repeatable validation-record function.

The synthetic app route normally builds its initial scalp during setup; imported
real-subject runs build it at Scalp model. Both routes support optional iterative
growth. DICOM conversion, fresh SPM segmentation, digitizer-specific preparation,
and some advanced exports remain service/script workflows. Earlier machine
tests do not constitute a fresh-install matrix for the newest app checkpoint;
see [Validation](validation.md) for the evidence and its limits.

## Next Checkpoint

1. Record the completed imported real-subject run and Windows/macOS growth runs
   using `nhpulseLogValidation`
   and review their environment records. Existing-project upgrades and fresh
   installs are distinct acceptance tests.
2. Repeat the GUI-only synthetic route from fresh clones on macOS and Windows;
   record versions, lead-field mode, reopen, focus, QC tabs, and STL inspection.
3. Exercise real ROAST solving through the app on supported test machines.
   Dummy success is not evidence of physical-model correctness.
4. Review and tag the next alpha after those checks. Keep development changes
   under Unreleased until a release is actually made.
5. Review the generated growth/manual captures before freezing an illustrated
   release guide. Authoring tooling and generated working files stay private.

## Integrated Application

The initial synthetic GUI route is implemented. The maintainer has reported
reaching manufacturing without script cells; reopening and individual UI/service
contracts are covered by regression tests. Further cross-platform acceptance
testing and better handling of long operations remain priorities.

Implement incrementally:

1. Implemented: persist accepted stage settings, selected subject/run, and
   workflow position per project. Continue regression testing restoration.
2. Implemented: guided New Project / New Run setup with synthetic anatomy,
   configuration registration, optional initial scalp, and independent outputs.
3. Implemented: execution controls for fit checks, initial candidates,
   solving/optimization, optional checkpointed iterative growth, final layouts,
   retention, and manufacturing. Prepared real-subject import and phone scan
   alignment/warp/electrical-label reconstruction are now exposed through the
   app; fresh DICOM conversion and SPM segmentation remain scripted.
4. Implemented: tabbed ordinary QC with popout/replacement/clear and hidden
   construction. Adapt interactive tools to that host incrementally.
5. Implemented: Activity phases/elapsed time, cooperative cancellation, and local
   error journals. Calls remain synchronous; external processes cannot be
   interrupted through the app. Extend checkpoints and recovery coverage.
6. Implemented: independent per-run settings/design intent with conservative
   migration; optional branches mark unused stages Not applicable. Preserve
   upstream products when later adding EEG to tES.
7. Implemented: preview downstream dependencies before execution. Versioned
   prior-run comparison and transactional recovery remain future work.
8. Bring inspection and exports together for currents, layouts, predicted
   fields/topographies, printouts, and manufacturing STLs.
9. Build further project lifecycle operations on the storage inspector. Display
   names, verified archive copies, navigation, and editable full-project
   duplication, previewed cleanup/quarantine/restore/purge, and copy-then-quarantine
   moves are implemented. Test those lifecycle actions across platforms on
   backed-up representative projects. Branch-from-stage and restoring archive
   copies as runnable projects remain future work.

Keep the walkthrough as a documented scripted counterpart to the application.
Continue testing real ROAST solves and prepared real-subject imports through
the app without removing the scripted counterpart.

## Continuing Quality Work

- Expand geometry assertions for holder bores, anchor connectivity, electrode
  placement, exclusions, and nonempty coordinated material outputs.
- Test accepted-plan replay, cache invalidation, relocation, and cancellation.
- Formalize montage, stimulation-current, prediction, and manufacturing export
  structures for use by external experimental-control and analysis projects.
- Extend provenance coverage as artifact types and workflow stages grow.
- Record MATLAB/dependency versions and distinguish automated product checks
  from user-reported GUI, solver, and physical-print observations.

These improvements can proceed without bundling private subject data or
making a complete GUI a prerequisite for using the toolbox.
