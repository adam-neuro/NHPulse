# NHPulse

NHPulse is a MATLAB research workflow for individualized non-human-primate
EEG/tES cap design. It extends the ROAST electric-field modeling toolbox with
utilities for synthetic/reviewer examples, subject-specific scalp and implant
registration, capMaker-style layout design, sparse tES targeting, EEG
interleaving, and PLA/TPE STL generation.

NHPulse is working research-software alpha. The application now supports a
guided synthetic workflow from project creation through dual-material STL
export, with persistent settings, dependency-aware stages, and tabbed QC
results. The scripted walkthrough remains available for inspecting every
setting and intermediate product. See [Release Notes](RELEASE_NOTES.md) for
the distinction between tagged releases and newer unreleased development.

## Reviewer Quick Start

For a dependency-light automated check before installing external packages, run
`nhpulseRunTests` from the repository root. This is separate from the anatomy
smoke test below. See [Automated Tests And CI](docs/testing.md) for coverage,
extended suites, and machine-readable reports.

Open MATLAB from the repository root and run:

```matlab
setNHPulsePath;
P = nhpulseConfigureLocalPaths('profile', 'syntheticMwe');
report = nhpulseCheckDependencies();
```

The dependency report is a lightweight file inventory: it does not launch
GetDP/Gmsh or load SPM native code. It prints the check currently running.
Files being present does not establish that macOS permits them to execute.
After resolving quarantine, explicitly test SPM reads/writes with
`nhpulseCheckDependencies('probeSpmIo',true)`; that opt-in check can trigger
macOS security prompts. See [troubleshooting](docs/troubleshooting.md#dependency-report-stalls-after-restoring-lib).

When called directly in an interactive MATLAB session, `setNHPulsePath` offers
once per session to save the current MATLAB path for future sessions. This is
optional and saves the entire current path, not just NHPulse. You can request
the prompt explicitly with `setNHPulsePath('savePath','ask')`, save without a
prompt with `'savePath',true`, or keep changes temporary with `'savePath',false`.
If MATLAB cannot write its saved path, the session remains usable and a warning
explains how to proceed. Scripted walkthroughs and app startup do not prompt.

For later sessions, running `nhpulseApp` from the repository root initializes
its support-folder paths automatically. If MATLAB cannot find `nhpulseApp`
itself, first change to the repository root or restore its saved path.

If the report lists missing dependencies, install those packages before running
the smoke test. A convenient local drop zone is `lib/` inside this repository;
for example, an SPM download may be left as `lib/spm`, `lib/spm12`, or
`lib/spm12-main`. `setNHPulsePath` searches `lib/` for diagnostic dependency
functions rather than requiring exact folder names. You can also point NHPulse
to dependencies installed elsewhere with:

```matlab
P = nhpulseConfigureLocalPaths('profile', 'syntheticMwe', 'useGui', true);
```

or by editing the generated `local.paths.json` file directly. Important fields
include `spmPath`, `iso2meshPath`, `cvxPath`, `getdpExecutable`, and
`gmshExecutable`; see [Configuration](docs/configuration.md) and
[Dependencies And Third-Party Notices](DEPENDENCIES.md) for details.

On macOS, freshly downloaded MATLAB dependencies may have quarantined MEX files.
After configuring paths, clear the quarantine attribute and restart MATLAB:

```matlab
nhpulseClearMacQuarantine({'spm', 'cvx', 'iso2mesh', 'getdp'})
```

If you are only fixing SPM, `nhpulseClearMacQuarantine('spm')` is enough. You
can also pass a direct folder path such as
`nhpulseClearMacQuarantine('/Users/you/Documents/MATLAB/NHPulse/lib/spm12-main')`.
For real ROAST/GetDP solves, also clear the folder containing the GetDP
executable if macOS reports that it cannot be verified.

After the dependency report says the synthetic smoke test is likely runnable,
run:

```matlab
setNHPulsePath;
P = nhpulseConfigureLocalPaths('profile', 'syntheticMwe');
report = nhpulseCheckDependencies();
smokeOut = nhpulseRunSyntheticSmokeTest('force', true, 'showFigures', true);
```

The smoke test records a small manifest-backed run that can immediately be
opened with `nhpulseApp(P.outputRoot)`. Older output folders are shown as
**Unregistered outputs** and can be adopted without moving their files.

### Application Route

After installation and dependency checks, launch:

```matlab
app = nhpulseApp(P.outputRoot);
```

For the synthetic demo, choose **New project > Synthetic demo**, select a new/empty project folder, and keep initial
scalp construction enabled. Use **Design choices** to choose combined tES/EEG
or EEG-only and whether implants apply. The workflow buttons cover crop and
exclusions, optional landmarks/target/implant selection, PLA fit check,
candidate placement, solving/optimization, optional iterative growth, final layout, Velcro retention,
and TPE/PLA STL generation. Stage settings persist per run and navigation per project;
ordinary QC plots appear in **Results**, while selection tools remain separate.

For an installation check, keep **Lead field and optimization > Settings >
Lead-field mode** at **dummy**. Those fields and currents are not physical
predictions. Real ROAST solves are explicitly selectable but remain synchronous,
with phase/elapsed-time feedback and cooperative cancellation in **Activity**.
Cancellation waits for external mesher/solver calls to return. Growth reuses
Modeling settings and saves per-phase checkpoints.

For prepared real-subject MRI/labels, choose **New project > Real subject** or
**Project > Import real subject...**. Import makes verified private input copies.
Optional phone-scan registration/warping and matching electrical-label generation
are available as workflow stages. Follow the
[real-subject GUI guide](docs/real_subject_workflow.md); fresh DICOM conversion
and SPM segmentation remain outside the app. See the
[application guide](docs/application.md) for the exact supported scope.

To inspect existing projects without rerunning or modifying them, choose
**Project > Storage inspector...** in the app, or run
`nhpulseStorageInspector(P.outputRoot)`. Its expandable dependency tree includes
shared-file references, sizes, missing/stale registrations, and a read-only
change-impact preview. Older folders without manifests remain file inventories,
not inferred dependency graphs. Explicit actions can also change display names
without changing IDs/files, or preview and create SHA-256-verified archive/backup
snapshots without removing originals. Snapshots are not relocated runnable
projects. See the [inspector guide](docs/storage_inspector.md).

The inspector's **Open in app** action navigates by saved path/ID even after
display-name changes. **Duplicate project...** previews and creates a relinked,
independently editable copy, including known external file dependencies, while
leaving the original untouched. This is distinct from archival backup; current
manifests and supported metadata are required for a verified working duplicate.

**Cleanup preview...** supports multi-selected artifacts, runs, or whole projects;
**Select all stale** finds outdated artifacts within the selected branch (select
Library explicitly for all projects). Cleanup first quarantines
files and registrations. **Open quarantine...** provides conflict-checked restore
and a separate permanent-deletion preview. **Move project...** verifies a copy
before quarantining its source. Read the [cleanup guide](docs/cleanup.md) before
executing these actions, especially when projects share inputs. Previews are
read-only; no automatic cleanup occurs.

After completing Manufacturing, leave that run selected in the app and record
the test with no path or mode arguments:

```matlab
validationRecord = nhpulseLogValidation;
```

The logger verifies the accepted cap's registered products and dependencies,
infers its saved lead-field mode, and appends environment information to
`docs/validation.md`. Review that entry before committing it. Optional implants
and fit checks are not required for runs that did not use them. See
[Validation](docs/validation.md) for explicit-run and legacy-script options.

### Scripted Route

Then open [exampleWalkthrough.m](exampleWalkthrough.m) and run the cells in
order. The default preset uses interactive GUI steps and dummy lead fields so a
reviewer can exercise the full cap-manufacturing path without waiting for long
finite-element solves. To run the same walkthrough without interaction:

```matlab
cfg = nhpulseExampleConfig('syntheticFast');
```

To exercise real ROAST/GetDP lead-field generation on the synthetic head, use:

```matlab
cfg = nhpulseExampleConfig('syntheticRoast');
```

For products generated by the scripted walkthrough, verify them with:

```matlab
verification = nhpulseVerifySyntheticWalkthrough();
```

That verifier expects the walkthrough's product layout. For app-created runs,
use the manifest/artifact checks and manual GUI acceptance procedure in
[Validation](docs/validation.md); do not assume the walkthrough verifier can
interpret every app project directory.

## Documentation

- [Release Notes](RELEASE_NOTES.md): first alpha and changes awaiting the next
  release.

- [Application](docs/application.md): guided synthetic setup, stage execution,
  optional workflow branches, artifact status, persistent settings, and QC tabs.
- [Run manifests and artifact provenance](docs/manifests.md)
- [Stable pipeline services](docs/services.md): explicit, workspace-independent
  stage APIs shared by scripts and the application.

- [Installation](docs/installation.md): MATLAB path setup, local paths, and
  third-party dependencies.
- [Synthetic Walkthrough](docs/synthetic_walkthrough.md): the supported public
  example from synthetic anatomy to STL files.
- [Troubleshooting](docs/troubleshooting.md): common setup, macOS quarantine,
  ROAST, GetDP, and output-path failures.
- [User Manual](docs/user_manual.md): conceptual workflow and where the major
  functions fit.
- [Illustrated Workflow Guide](docs/illustrated_guide.md): downloadable PDF with
  synthetic screenshots, stage settings, and linked artifact dependencies.
- [API Reference](docs/api_reference.md): public setup, modeling, optimization,
  manufacturing, and quality-control utilities.
- [3D Printing And Fabrication](docs/fabrication.md): printer-validation
  coupons, local cap test crops, tested PLA/TPE setup, Cura slicing, and the
  optional TAZ Pro G-code patcher.
- [Configuration](docs/configuration.md): `local.paths.json` and
  `nhpulseExampleConfig` presets.
- [EEG Placement Modes](docs/eeg_layouts.md): uniform coverage, strict bilateral
  pairing, and landmark-based 10-20-inspired sites.
- [EEG Wire Routing](docs/wire_routing.md): noninteractive bundle-exit,
  obstacle-aware lead-route, and cup-notch orientation proposals.
- [Validation](docs/validation.md): smoke tests, verification, and manual test
  expectations.
- [Automated Tests And CI](docs/testing.md): one-command regression suites,
  prerequisites, failure reports, and GitHub Actions.
- [Research Use](docs/research_use.md): preliminary EEG/tES applications and
  conference presentations.
- [Example Data](docs/example_data.md): why generated synthetic data are used
  instead of committing real MRI/scan products.
- [Dependencies And Third-Party Notices](DEPENDENCIES.md): MATLAB toolboxes,
  ROAST, SPM, iso2mesh, CVX, GetDP, Gmsh, and macaque tissue priors.
- [Citation](CITATION.md): citations for NHPulse, ROAST, optimization methods,
  and macaque tissue priors.

## What NHPulse Adds

- Synthetic ROAST-ready NHP-like anatomy for reproducible public examples.
- ROAST-compatible wrappers for custom capMaker electrode layouts and optional
  subject-specific tissue/implant handling.
- Scalp, phone-scan, digitizer-trace, fiducial, headpost, chamber, ear, and
  painted exclusion utilities.
- Iterative tES candidate growth with surrogate prediction and UCB-style
  exploration.
- Sparse tES optimization and channel-count sweep utilities.
- EEG layout interleaving that respects tES contacts and manufacturing
  exclusions.
- capMaker manufacturing helpers for electrode holders, rails, recommended
  Velcro attachment loops, legacy chin straps, fit-check scaffolds, STL export,
  and QC/inspection figures.

## Relationship To ROAST

This repository includes and modifies ROAST:

> Huang, Y., Datta, A., Bikson, M., Parra, L.C. Realistic vOlumetric-Approach
> to Simulate Transcranial Electric Stimulation -- ROAST -- a fully automated
> open-source pipeline. Journal of Neural Engineering 16(5), 2019.
> <https://doi.org/10.1088/1741-2552/ab208d>

The upstream ROAST README is preserved at
[docs/ROAST_README.md](docs/ROAST_README.md). Please see
[CITATION.md](CITATION.md) for citation details.

## Project Lead And Funding

NHPulse is developed by Adam C. Snyder at the University of Rochester. More
information about the research group is available from the
[Snyder Lab website](https://adams-lab.weebly.com/). The project was supported
by the NIH BRAIN Initiative under grant R34 NS143690.

## Caveats

- NHPulse is research software. It is not a medical device and is not validated
  for clinical decision-making.
- Real MRI, phone/LiDAR scans, animal photographs, lead fields, and STL/G-code
  products should remain outside git.
- Full ROAST/GetDP solves can still be slow, even when the synthetic example is
  small. The default walkthrough uses dummy lead fields for reviewer speed.

## License

ROAST is distributed under GPL version 3 or later, with notes in
[LICENSE.md](LICENSE.md) and [docs/ROAST_README.md](docs/ROAST_README.md).
Unless otherwise stated, added NHPulse workflow code in this repository should
be treated as part of the same GPL-licensed research codebase.
