# NHPulse Roadmap

Updated for v0.2.0-alpha, December 4, 2026. This records development priorities rather than
promising release dates. The public package remains research-software alpha.

## Current Baseline

- Public synthetic walkthrough from generated anatomy to a combined EEG/tES
  layout and dual-material cap STLs, with dummy and real ROAST lead-field modes.
- Maintainer-reported fresh-install walkthrough completion on two Macs and
  Windows; the latest Windows completion used dummy lead fields.
- Printed subject-specific caps using the reinforced Velcro-loop design.
- Manifest/dependency tracking, explicit stage services, a thin application
  shell, and shared stage settings/presets.
- Setup/dependency helpers, user and fabrication documentation, printer-test
  utilities, automated checks, and a repeatable validation-record function.

The script walkthrough is currently the complete supported workflow. The app
can reopen projects, inspect artifacts, and launch specialized tools, but it
does not yet replace every walkthrough stage.

## Next Checkpoint

1. Record completed machine tests using `nhpulseLogValidation` and review the
   entries in the validation document.
2. Use v0.2.0-alpha as the baseline for subsequent application development.
3. Add annotated screenshots that explain selection goals and the final cap.

## Integrated Application

The next application milestone is a synthetic project that a new user can
create, complete in dummy mode, close, reopen, and inspect/export without
running script cells or restoring workspace variables.

Implement incrementally:

1. Implemented: persist accepted stage settings, selected subject/run, and
   workflow position per project. Continue regression testing restoration.
2. Implemented: guided New Project / New Run setup with synthetic anatomy,
   configuration registration, optional initial scalp, and independent outputs.
3. Expose the remaining stage services through application execution controls.
4. Add progress, elapsed time, useful error reports, and resumable intermediate
   products for longer operations; start with one operation at a time.
5. Preview downstream invalidation before accepting upstream changes and
   preserve prior runs for comparison/recovery.
6. Collect QC plots in a tabbed results area, then adapt interactive tools to
   that host as their figure/callback interfaces are revised.
7. Bring inspection and exports together for currents, layouts, predicted
   fields/topographies, printouts, and manufacturing STLs.

Keep the walkthrough as a documented scripted counterpart to the application.
After the dummy route works, exercise real ROAST solves through it and then
extend guided setup to real-subject inputs.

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
