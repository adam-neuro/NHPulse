# Validation

## Latest Reported Acceptance

On December 15, 2026, the maintainer reported completing the imported real-subject
GUI workflow through manufacturing, including ROAST lead fields and iterative
candidate growth. This is an end-to-end execution observation, not a claim of
electric-field accuracy, physical fit, or a newly printed cap. Use the logger
below on that test machine to append its environment and product-verification
record; this prose is not a substitute for that record.

## Automated Regression Coverage

Run `nhpulseRunTests` from the repository root for the consolidated fast suite.
The [testing guide](testing.md) describes extended graphics/integration suites,
JSON/JUnit reports, and the GitHub Actions checks on Linux and Windows.
These automated fixture tests do not replace the completed-run records below.

The app execution regression rejects active counts below two, noninteger counts,
and counts above the candidate pool before solving. It then optimizes 2, 3, 5,
and 7 active contacts from a saved dummy basis, checks zero net current plus
per-channel and total-current limits, and verifies that the lead-field
path/fingerprint did not change. This tests optimization/reuse
plumbing; it does not invoke GetDP or establish targeting quality.
Use `nhpulseTestAppExecution('includeGrowth',true,'activeElectrodeCount',3)` to
exercise growth and final tES/EEG assembly with an odd active-contact count.

`nhpulseTestArtifactResolutionScope` verifies that input resolution checks only
the requested artifact and all its ancestors, still detects same-sized ancestor
edits on repeated calls, and rejects missing parents/cycles. Full manifest
verification remains unchanged. `nhpulseTestOperations` includes a cancellation
queued during a simulated blocking solver and checks that the next phase is not
announced. This is a callback/checkpoint test, not termination of a real GetDP job.
`nhpulseTestRealSubjectImport('showQc',true,'includeElectricalGeometry',true)`
checks initial hidden visibility of actual phone/electrical QC figures and their
collection into app tabs. Native file-picker focus should also be retested on the
target desktop OS.
`nhpulseTestAppExecution('includeGrowth',true,'includeRestart',true)` additionally
replaces a larger layout with four candidates in the same run, verifies the old
grown alias becomes stale, solves the smaller dummy model, and grows it to six
without deleting outputs.

`nhpulseTestRealSubjectImport` exercises real-subject import using generated toy
files, including verified input copies, matching grids, explicit head surface
mask use, app-driven scan preparation/rigid registration/warp/crop, and rejection
of missing derived electrical labels. It also checks MRI-only import and rejects
misaligned labels before creating products. Add
`'includeElectricalGeometry',true` to exercise physical whole-skin reconstruction
and revoxelization without GetDP. This is not a real-subject fit or solver validation.

NHPulse currently combines lightweight automated checks with documented manual
reviewer tests. The manual pieces are intentional because several workflow
steps involve MATLAB figure GUIs and STL inspection.

## Dependency Report

```matlab
setNHPulsePath;
report = nhpulseCheckDependencies();
```

This reports obvious missing MATLAB products, functions, and external solver
paths.

## Smoke Test

```matlab
smokeOut = nhpulseRunSyntheticSmokeTest('force', true, 'showFigures', true);
```

The smoke test creates synthetic anatomy, builds a scalp cache, and places a
small custom cap layout. It intentionally stops before long ROAST/GetDP solves.

## Full Synthetic Walkthrough Verification

After running `exampleWalkthrough.m`:

```matlab
verification = nhpulseVerifySyntheticWalkthrough();
```

The verifier checks expected product classes:

- synthetic T1 and hard-label mask,
- scalp and printer-bed mesh caches,
- ear/painted exclusions,
- headpost placement and keepout,
- target voxel selection,
- fit-check STL,
- tES candidate and tES+EEG layout reports,
- Velcro anchor plan,
- final TPE/PLA manufacturing STLs,
- optional real ROAST lead-field result.

## Provenance Self-Tests

After a completed synthetic walkthrough or imported real-subject run on a test machine, append an environment and
validation record to this document:

```matlab
% Run once, leaving the intended completed run selected in the app:
validationRecord = nhpulseLogValidation('notes', ...
    'Imported real subject: ROAST solving and growth completed through manufacturing.');
```

Leave the completed run selected in the app. No populated workspace, subject ID,
or lead-field-mode argument is required. The logger uses the app's selected run,
then a workspace `context`/`projectContext` or `cfg.outputDir`, and otherwise
opens a manifest picker. Multiple open app runs require an explicit selection.
For example, `nhpulseLogValidation(app.GetContext())` or
`nhpulseLogValidation(projectFolder,'runId',runId)` selects a specific run.

For manifest-backed runs, the logger checks final cap products and their actual
ancestry, including fingerprints and saved solver products. It infers the mode
from the accepted montage's saved solve, even if Modeling settings have since
changed. EEG-only mode is recorded as `none`. Optional implants, growth, and
fit-check products are not obligatory. An explicit `leadFieldMode` is only a
consistency check and cannot override the saved solve. A stale accepted input
prevents appending; unrelated old attempts do not.

Legacy folders without manifests still use the scripted filename checks and
require explicit `leadFieldMode` and, when nondefault, `subjectId`.

The logger then
appends a dated entry with OS, MATLAB release/version, installed products,
checkout revision, inferred lead-field mode (or legacy tester declaration), and tester notes. Review and
commit the resulting document. Each call appends a new record. No machine
name, username, or local output path is included. The recorded HEAD does not
establish whether uncommitted changes were present. Product checks and a
recorded mode do not independently validate numerical or physical results.

With no observations, simply run `validationRecord = nhpulseLogValidation;`.
Verification hashes the saved products and dependencies, so a large real-subject
run can take longer than merely appending text. A failure appends no successful
validation entry. Keep the reported stale/missing products for diagnosis rather
than deleting a solve to force a pass. The record is written in the checkout
running this function, not automatically in a separate development checkout or
on GitHub.

```matlab
nhpulseTestManifestRecorder;
nhpulseTestProjectInspection;
nhpulseTestServiceLayer;
nhpulseTestApplicationShell;
nhpulseTestAppSession;
nhpulseTestSyntheticSetup;
nhpulseTestSyntheticImplantTrace;
nhpulseTestPrinterCoupons;
nhpulseTestFigurePlacement;
nhpulseTestScrollableText;
nhpulseTestGuiAcceptance;
nhpulseTestValidationLogger;
```

These fast tests use temporary files only. They verify manifest round trips,
fingerprints, stale dependency propagation, artifact hierarchy checks, project
opening, read-only legacy discovery, and dry-run import behavior.
The service-layer test additionally checks explicit context resolution,
workspace independence, stale-input rejection, and dependency refresh.
The application-shell test opens a hidden project window and verifies project,
subject, run, workflow, and artifact-table population. It also verifies legacy
artifact display and explicit import into a subject-labeled inventory run.
The printer-coupon test generates the flat dual-material coupon, the curved
dome-and-rail coupon, and a coordinated local crop, then verifies that every
expected STL and report is nonempty.
The figure-placement test checks oversized classic and application windows,
subsequent resizing, and preservation of MATLAB's global figure defaults.

## Manual Checks

### Application Checkpoint: December 8, 2026

The maintainer reports reaching final manufacturing for a new synthetic project
using only the app GUI. This was not recorded as a fresh-install validation
entry with machine/version/mode details, so it should not be treated as one.
Earlier Mac/Windows walkthrough reports below refer to their own snapshots.

During development leading to this checkpoint, local automated checks exercised
dummy app execution, optional branches, session restoration, dialogs, root-only
startup, focus callbacks, tabbed plot data/cameras/annotations/legends/colorbars,
and hidden QC creation with visible fallback. A separate coarse synthetic
manufacturing check reached both TPE and PLA STLs. These tests have different
scope from real solver accuracy or a physical cap fit test.

For the next fresh-clone app acceptance test:

1. Record the checkout, OS, MATLAB version, dependencies, and lead-field mode.
2. Complete dependency setup, launch `nhpulseApp`, and create a new synthetic
   project with initial scalp construction enabled.
3. Follow the standard combined workflow through final layout and Velcro
   retention. Check accepted/canceled selections and saved-plan replay.
4. Generate a PLA fit check and use View saved fit check. Confirm that it first
   appears in Results without a transient standalone window, and test orbit,
   color scales, plot popout, and closing/clearing tabs.
5. Generate both material STLs and inspect them in a slicer. Close/reopen the
   app and verify restored settings/run/stage and artifact inspection.
6. Exercise EEG-only and implant-free choices separately; targeting and implant
   inputs must not become obligatory for those designs.
7. Record any real ROAST app solve separately from dummy completion, including
   observed completion or failure/recovery details.

For app-created runs, `nhpulseVerifyRun(app.GetContext())` checks accepted
products without appending a record; `nhpulseLogValidation` adds the environment
record after those checks pass. `nhpulseVerifySyntheticWalkthrough` retains its
legacy scripted-file checks. QC tabs are session-local views, not validation records.

### Maintainer-Reported Growth Checkpoint

The maintainer reports completing iterative growth on existing projects through
manufacturing on both Windows and macOS. The environment and per-run modes were
not captured by the old logger; the updated logger can record them from those
saved runs. These reports demonstrate workflow completion, not a complete
fresh-install/version matrix, numerical validation, or print-fit certification.

### Visual Inspection

For a reviewer-oriented run, inspect:

- crop-plane QC figure,
- ear/painted exclusion GUI or saved exclusion report,
- headpost placement/keepout QC,
- tES growth and EEG layout QC figures,
- Velcro anchor placement QC,
- final manufacturing QC figure,
- exported STL files in slicer or mesh-viewer software.

## Recorded Walkthrough Validations

### 2026-12-04 15:29:19 -0500 - PCWIN64

OS: Microsoft Windows [Version 10.0.26200.9974]

MATLAB: 26.1.0.3276743 (R2026a) Update 3 (2026a).

Checkout HEAD: `a5cad99d419d55259b0df181041a60c7bb248f33` (uncommitted changes not assessed).

Walkthrough: `nhpulseSyntheticDemo`, user-reported lead-field mode `dummy`.

Automatic product verification: PASS (16/16 required checks).

Product checks do not establish numerical accuracy, physical fit, or success of every GUI interaction.

Tester observations: Fresh Windows clone/install test completed through final dual-material STL export. GUI and dependency issues encountered during testing were addressed before completion.

Installed MATLAB products (not necessarily all required): 5G Toolbox 26.1; AUTOSAR Blockset 26.1; Aerospace Blockset 26.1; Aerospace Toolbox 26.1; Antenna Toolbox 26.1; Audio Toolbox 26.1; Automated Driving Toolbox 26.1; Bioinformatics Toolbox 26.1; Bluetooth Toolbox 26.1; C2000 Microcontroller Blockset 26.1; Communications Toolbox 26.1; Computer Vision Toolbox 26.1; Control System Toolbox 26.1; Curve Fitting Toolbox 26.1; DDS Blockset 26.1; DSP HDL Toolbox 26.1; DSP System Toolbox 26.1; Data Acquisition Toolbox 26.1; Database Toolbox 26.1; Datafeed Toolbox 26.1; Deep Learning HDL Toolbox 26.1; Deep Learning Toolbox 26.1; Econometrics Toolbox 26.1; Embedded Coder 26.1; Financial Instruments Toolbox 26.1; Financial Toolbox 26.1; Fixed-Point Designer 26.1; Fuzzy Logic Toolbox 26.1; GPU Coder 26.1; Global Optimization Toolbox 26.1; HDL Coder 26.1; HDL Verifier 26.1; Image Acquisition Toolbox 26.1; Image Processing Toolbox 26.1; Industrial Communication Toolbox 26.1; Instrument Control Toolbox 26.1; LTE Toolbox 26.1; Lidar Toolbox 26.1; MATLAB 26.1; MATLAB Coder 26.1; MATLAB Compiler 26.1; MATLAB Compiler SDK 26.1; MATLAB Report Generator 26.1; MATLAB Test 26.1; Mapping Toolbox 26.1; Medical Imaging Toolbox 26.1; Mixed-Signal Blockset 26.1; Model Predictive Control Toolbox 26.1; Model-Based Calibration Toolbox 26.1; Motor Control Blockset 26.1; Navigation Toolbox 26.1; Optimization Toolbox 26.1; Parallel Computing Toolbox 26.1; Partial Differential Equation Toolbox 26.1; Phased Array System Toolbox 26.1; Powertrain Blockset 26.1; Predictive Maintenance Toolbox 26.1; RF Blockset 26.1; RF PCB Toolbox 26.1; RF Toolbox 26.1; ROS Toolbox 26.1; Radar Toolbox 26.1; Raspberry Pi Blockset 26.1; Reinforcement Learning Toolbox 26.1; Requirements Toolbox 26.1; Risk Management Toolbox 26.1; Robotics System Toolbox 26.1; Robust Control Toolbox 26.1; STM32 Microcontroller Blockset 26.1; Satellite Communications Toolbox 26.1; Sensor Fusion and Tracking Toolbox 26.1; SerDes Toolbox 26.1; Signal Integrity Toolbox 26.1; Signal Processing Toolbox 26.1; SimBiology 26.1; SimEvents 26.1; Simscape 26.1; Simscape Battery 26.1; Simscape Driveline 26.1; Simscape Electrical 26.1; Simscape Fluids 26.1; Simscape Multibody 26.1; Simulink 26.1; Simulink 3D Animation 26.1; Simulink Check 26.1; Simulink Code Inspector 26.1; Simulink Coder 26.1; Simulink Compiler 26.1; Simulink Control Design 26.1; Simulink Coverage 26.1; Simulink Design Optimization 26.1; Simulink Design Verifier 26.1; Simulink Desktop Real-Time 26.1; Simulink FMU Builder 26.1; Simulink Fault Analyzer 26.1; Simulink PLC Coder 26.1; Simulink Real-Time 26.1; Simulink Report Generator 26.1; Simulink Test 26.1; SoC Blockset 26.1; Spreadsheet Link 26.1; Stateflow 26.1; Statistical Parametric Mapping 26.10.01; Statistics and Machine Learning Toolbox 26.1; Symbolic Math Toolbox 26.1; System Composer 26.1; System Identification Toolbox 26.1; Text Analytics Toolbox 26.1; UAV Toolbox 26.1; Vehicle Dynamics Blockset 26.1; Vehicle Network Toolbox 26.1; Vision HDL Toolbox 26.1; WLAN Toolbox 26.1; Wavelet Toolbox 26.1; Wireless HDL Toolbox 26.1; Wireless Network Toolbox 26.1; Wireless Testbench 26.1.

## Optional Workflow Regression

`nhpulseTestExplicitRoastLocations` checks fresh projects without a legacy
coordinate file, selection beside an unrelated legacy montage, preprocessing,
and explicit engine dispatch. The ROAST entry is intercepted; this is not a
complete real mesh/GetDP solve. `nhpulseTestDataReportLoading` checks lightweight
legacy loading, handle removal, and unchanged root defaults; legacy figure replay
is allowed. `nhpulseTestCleanupSavedFigures` checks that new data-only reports
do not replay QC during cleanup. `nhpulseTestFrontMeshPicking` checks nearest
forward triangle hits, and `nhpulseTestQuarantineLocations` checks overlapping
indexed roots and early destination validation.
`nhpulseTestCancelledStageQc` checks collection of
completed QC when the following selector is cancelled. Visible-QC app execution
also checks that retention/manufacturing do not replay the saved layout figure.

`nhpulseTestDependencyInventory` places sentinel functions on a temporary path
to prove the default report does not call global `ver`, execute shell commands,
or run SPM read/write code. It also checks phase messages, static missing-MEX
detection, executable lookup through PATH, and opt-in native-test behavior.
These are inventory/control-flow tests, not a macOS Gatekeeper validation.

`nhpulseTestOperations` checks cooperative cancellation, local data-only journals,
error details, sink cleanup, and downstream-impact traversal.
`nhpulseTestRunSettings` checks two-run setting isolation, reopening, project-wide
prompt preferences, and conservative migration of version-one session files.
The app execution test also verifies stage completion journals, requests cancel
through the Activity button, and checks that controls recover afterwards.
These tests do not establish interruption/recovery inside external executables.

`nhpulseTestAppExecution` exercises the app's fit-check, candidate-layout,
dummy lead-field/optimization (including reuse), and final-layout buttons.
It also verifies that fit-check generation/replay works without a layout.
The exclusion-loading regression includes saved ear zones and an implant keepout.
This is not a physical ROAST/GetDP solver validation.

Use `nhpulseTestAppExecution('includeManufacturing',true)` to extend that check
through automatic retention planning and coarse-resolution TPE/PLA STL export.
These coarse test products are not validated manufacturing designs.

Use `nhpulseTestAppExecution('includeGrowth',true)` to exercise the optional
growth stage with its default two rounds/two new candidates, then assemble the
final EEG/tES layout from the resulting montage's registered candidate parent.
Combine this with `includeManufacturing=true` and `showQc=true` for the full
dummy app route, deferred growth QC, and coarse STL export.
`nhpulseTestCandidateGrowth` separately tests interruption before an expanded
lead-field solve, checkpoint resume, unchanged earlier products, completed-run
replay, retained starting coordinates, and current manifest ancestry. It uses
small dummy lead fields; these checks do not validate real FEM results or
recovery inside an external solver.

`nhpulseTestRoastRunTag` mocks only the ROAST engine boundary to verify actual
simulation-tag routing when an existing solve is reused, and rejection of
incomplete products before manifest registration. The growth recovery test also
inserts an older request-only checkpoint and verifies that retry repairs it.
Neither test performs a physical ROAST/GetDP solve.

`nhpulseTestManufacturingBedClearance('exportStls',true)` uses a small tilted
surface with tES/EEG centers above the bed and holder corners below it, while
the Velcro anchor is higher. It verifies a single rigid lift, unchanged model
coordinates and holder axes, anchor planning in the unshifted model frame, and
coarse closed STL export. It does not certify print strength or animal fit.

`nhpulseTestApplicationDialogs` checks the compact settings dialog and the
routine-confirmation suppression checkbox. Session tests check that the
confirmation preference survives reopening a project.

`nhpulseTestAppStartupAndFocus` temporarily restores MATLAB's default path,
adds only the repository root, and launches the app. It checks support-path
initialization and the lifecycle of focus-return callbacks for retained tools.
OS foreground-window behavior should also be checked manually on each platform.

`nhpulseTestResultsPanel` checks tabbed plot data, legends/colorbars, annotations,
3D cameras, tiled layouts, popout/replacement/clear, and isolation of selection
tools. Run `nhpulseTestAppExecution('showQc',true)` to check collection of real
fit-check QC figures during the dummy workflow. Results-tab rendering should
also be inspected on macOS and Windows.

`nhpulseTestDeferredQcFigures` checks that app-aware QC is created hidden,
selection tools remain visible, hidden tiled layouts collect correctly, and
unsupported QC windows become accessible again. The app execution test also
exercises **View saved fit check** with this deferred-display path.

`nhpulseTestWorkflowPanelSizing` opens a temporary app window at several heights
to check that the stage list retains multiple visible rows and the description
shrinks first. The workflow panel scrolls when the window is too small for all
of its controls.

Run `nhpulseTestOptionalWorkflows` after `setNHPulsePath` to check EEG-only
layout registration without a target/montage, headpost placement without a
trace, and disabled app stages for implant-free recording-only designs.


### 2026-12-09 15:25:16 -0500 - PCWIN64

OS: Microsoft Windows [Version 10.0.26200.9974]

MATLAB: 26.1.0.3276743 (R2026a) Update 3 (2026a).

Checkout HEAD: `2937bcec2f9e43b786ee28d93b34ebfd68c234c8` (uncommitted changes not assessed).

Run subject: `newProject`, lead-field mode `roast` (accepted montage lead-field options).

Automatic product verification: PASS (25/25 required checks).

Product checks do not establish numerical accuracy, physical fit, or success of every GUI interaction.

Installed MATLAB products (not necessarily all required): 5G Toolbox 26.1; AUTOSAR Blockset 26.1; Aerospace Blockset 26.1; Aerospace Toolbox 26.1; Antenna Toolbox 26.1; Audio Toolbox 26.1; Automated Driving Toolbox 26.1; Bioinformatics Toolbox 26.1; Bluetooth Toolbox 26.1; C2000 Microcontroller Blockset 26.1; Communications Toolbox 26.1; Computer Vision Toolbox 26.1; Control System Toolbox 26.1; Curve Fitting Toolbox 26.1; DDS Blockset 26.1; DSP HDL Toolbox 26.1; DSP System Toolbox 26.1; Data Acquisition Toolbox 26.1; Database Toolbox 26.1; Datafeed Toolbox 26.1; Deep Learning HDL Toolbox 26.1; Deep Learning Toolbox 26.1; Econometrics Toolbox 26.1; Embedded Coder 26.1; Financial Instruments Toolbox 26.1; Financial Toolbox 26.1; Fixed-Point Designer 26.1; Fuzzy Logic Toolbox 26.1; GPU Coder 26.1; Global Optimization Toolbox 26.1; HDL Coder 26.1; HDL Verifier 26.1; Image Acquisition Toolbox 26.1; Image Processing Toolbox 26.1; Industrial Communication Toolbox 26.1; Instrument Control Toolbox 26.1; LTE Toolbox 26.1; Lidar Toolbox 26.1; MATLAB 26.1; MATLAB Coder 26.1; MATLAB Compiler 26.1; MATLAB Compiler SDK 26.1; MATLAB Report Generator 26.1; MATLAB Test 26.1; Mapping Toolbox 26.1; Medical Imaging Toolbox 26.1; Mixed-Signal Blockset 26.1; Model Predictive Control Toolbox 26.1; Model-Based Calibration Toolbox 26.1; Motor Control Blockset 26.1; Navigation Toolbox 26.1; Optimization Toolbox 26.1; Parallel Computing Toolbox 26.1; Partial Differential Equation Toolbox 26.1; Phased Array System Toolbox 26.1; Powertrain Blockset 26.1; Predictive Maintenance Toolbox 26.1; RF Blockset 26.1; RF PCB Toolbox 26.1; RF Toolbox 26.1; ROS Toolbox 26.1; Radar Toolbox 26.1; Raspberry Pi Blockset 26.1; Reinforcement Learning Toolbox 26.1; Requirements Toolbox 26.1; Risk Management Toolbox 26.1; Robotics System Toolbox 26.1; Robust Control Toolbox 26.1; STM32 Microcontroller Blockset 26.1; Satellite Communications Toolbox 26.1; Sensor Fusion and Tracking Toolbox 26.1; SerDes Toolbox 26.1; Signal Integrity Toolbox 26.1; Signal Processing Toolbox 26.1; SimBiology 26.1; SimEvents 26.1; Simscape 26.1; Simscape Battery 26.1; Simscape Driveline 26.1; Simscape Electrical 26.1; Simscape Fluids 26.1; Simscape Multibody 26.1; Simulink 26.1; Simulink 3D Animation 26.1; Simulink Check 26.1; Simulink Code Inspector 26.1; Simulink Coder 26.1; Simulink Compiler 26.1; Simulink Control Design 26.1; Simulink Coverage 26.1; Simulink Design Optimization 26.1; Simulink Design Verifier 26.1; Simulink Desktop Real-Time 26.1; Simulink FMU Builder 26.1; Simulink Fault Analyzer 26.1; Simulink PLC Coder 26.1; Simulink Real-Time 26.1; Simulink Report Generator 26.1; Simulink Test 26.1; SoC Blockset 26.1; Spreadsheet Link 26.1; Stateflow 26.1; Statistical Parametric Mapping 26.10.01; Statistics and Machine Learning Toolbox 26.1; Symbolic Math Toolbox 26.1; System Composer 26.1; System Identification Toolbox 26.1; Text Analytics Toolbox 26.1; UAV Toolbox 26.1; Vehicle Dynamics Blockset 26.1; Vehicle Network Toolbox 26.1; Vision HDL Toolbox 26.1; WLAN Toolbox 26.1; Wavelet Toolbox 26.1; Wireless HDL Toolbox 26.1; Wireless Network Toolbox 26.1; Wireless Testbench 26.1.


### 2026-12-09 15:29:40 -0500 - MACA64

OS: ProductName: macOS ProductVersion: 26.7.3 BuildVersion: 25G342

MATLAB: 25.1.0.2973910 (R2025a) Update 1 (2025a).

Checkout HEAD: `1201668efa08d43f89a49c2fc8e7a0554429dc14` (uncommitted changes not assessed).

Run subject: `nhpulseSyntheticDemo`, lead-field mode `roast` (accepted montage lead-field options).

Automatic product verification: PASS (25/25 required checks).

Product checks do not establish numerical accuracy, physical fit, or success of every GUI interaction.

Installed MATLAB products (not necessarily all required): 5G Toolbox 25.1; AUTOSAR Blockset 25.1; Aerospace Blockset 25.1; Aerospace Toolbox 25.1; Antenna Toolbox 25.1; Audio Toolbox 25.1; Automated Driving Toolbox 25.1; Bioinformatics Toolbox 25.1; Bluetooth Toolbox 25.1; Communications Toolbox 25.1; Computer Vision Toolbox 25.1; Control System Toolbox 25.1; Curve Fitting Toolbox 25.1; DDS Blockset 25.1; DSP HDL Toolbox 25.1; DSP System Toolbox 25.1; Database Toolbox 25.1; Datafeed Toolbox 25.1; Deep Learning Toolbox 25.1; Econometrics Toolbox 25.1; Embedded Coder 25.1; Financial Instruments Toolbox 25.1; Financial Toolbox 25.1; Fixed-Point Designer 25.1; Fuzzy Logic Toolbox 25.1; Global Optimization Toolbox 25.1; HDL Coder 25.1; Image Acquisition Toolbox 25.1; Image Processing Toolbox 25.1; Industrial Communication Toolbox 25.1; Instrument Control Toolbox 25.1; LTE Toolbox 25.1; Lidar Toolbox 25.1; MATLAB 25.1; MATLAB Coder 25.1; MATLAB Compiler 25.1; MATLAB Compiler SDK 25.1; MATLAB Report Generator 25.1; MATLAB Test 25.1; Mapping Toolbox 25.1; Medical Imaging Toolbox 25.1; Mixed-Signal Blockset 25.1; Model Predictive Control Toolbox 25.1; Motor Control Blockset 25.1; Navigation Toolbox 25.1; Optimization Toolbox 25.1; Parallel Computing Toolbox 25.1; Partial Differential Equation Toolbox 25.1; Phased Array System Toolbox 25.1; Powertrain Blockset 25.1; Predictive Maintenance Toolbox 25.1; RF Blockset 25.1; RF PCB Toolbox 25.1; RF Toolbox 25.1; ROS Toolbox 25.1; Radar Toolbox 25.1; Reinforcement Learning Toolbox 25.1; Requirements Toolbox 25.1; Risk Management Toolbox 25.1; Robotics System Toolbox 25.1; Robust Control Toolbox 25.1; Satellite Communications Toolbox 25.1; Sensor Fusion and Tracking Toolbox 25.1; SerDes Toolbox 25.1; Signal Processing Toolbox 25.1; SimBiology 25.1; SimEvents 25.1; Simscape 25.1; Simscape Battery 25.1; Simscape Driveline 25.1; Simscape Electrical 25.1; Simscape Fluids 25.1; Simscape Multibody 25.1; Simulink 25.1; Simulink Check 25.1; Simulink Coder 25.1; Simulink Compiler 25.1; Simulink Control Design 25.1; Simulink Coverage 25.1; Simulink Design Optimization 25.1; Simulink Design Verifier 25.1; Simulink Fault Analyzer 25.1; Simulink PLC Coder 25.1; Simulink Report Generator 25.1; Simulink Test 25.1; Stateflow 25.1; Statistical Parametric Mapping 25.01.02; Statistics and Machine Learning Toolbox 25.1; Symbolic Math Toolbox 25.1; System Composer 25.1; System Identification Toolbox 25.1; Text Analytics Toolbox 25.1; UAV Toolbox 25.1; Vehicle Dynamics Blockset 25.1; WLAN Toolbox 25.1; Wavelet Toolbox 25.1; Wireless HDL Toolbox 25.1; Wireless Testbench 25.1.


### 2026-12-15 14:17:13 -0500 - PCWIN64

OS: Microsoft Windows [Version 10.0.19045.6456]

MATLAB: 24.1.0.2653294 (R2024a) Update 5 (2024a).

Checkout HEAD: `5e6e00b6292f698180f8314e17489d7b0e210c6a` (uncommitted changes not assessed).

Run subject: `subject01`, lead-field mode `roast` (accepted montage lead-field options).

Automatic product verification: PASS (31/31 required checks).

Product checks do not establish numerical accuracy, physical fit, or success of every GUI interaction.

Installed MATLAB products (not necessarily all required): 5G Toolbox 24.1; AUTOSAR Blockset 24.1; Aerospace Blockset 24.1; Aerospace Toolbox 24.1; Antenna Toolbox 24.1; Audio Toolbox 24.1; Automated Driving Toolbox 24.1; Bioinformatics Toolbox 24.1; Bluetooth Toolbox 24.1; C2000 Microcontroller Blockset 24.1; Communications Toolbox 24.1; Computer Vision Toolbox 24.1; Control System Toolbox 24.1; Curve Fitting Toolbox 24.1; DDS Blockset 24.1; DSP HDL Toolbox 24.1; DSP System Toolbox 24.1; Data Acquisition Toolbox 24.1; Database Toolbox 24.1; Datafeed Toolbox 24.1; Deep Learning HDL Toolbox 24.1; Deep Learning Toolbox 24.1; Econometrics Toolbox 24.1; Embedded Coder 24.1; FastICA for Matlab 7.x and 6.x 2.5,; Filter Design HDL Coder 24.1; Financial Instruments Toolbox 24.1; Financial Toolbox 24.1; Fixed-Point Designer 24.1; Fuzzy Logic Toolbox 24.1; GPU Coder 24.1; Global Optimization Toolbox 24.1; HDL Coder 24.1; HDL Verifier 24.1; Image Acquisition Toolbox 24.1; Image Processing Toolbox 24.1; Industrial Communication Toolbox 24.1; Instrument Control Toolbox 24.1; LTE Toolbox 24.1; Lidar Toolbox 24.1; MATLAB 24.1; MATLAB Coder 24.1; MATLAB Compiler 24.1; MATLAB Compiler SDK 24.1; MATLAB Report Generator 24.1; MATLAB Test 24.1; Mapping Toolbox 24.1; Medical Imaging Toolbox 24.1; Mixed-Signal Blockset 24.1; Model Predictive Control Toolbox 24.1; Model-Based Calibration Toolbox 24.1; Motor Control Blockset 24.1; Navigation Toolbox 24.1; Optimization Toolbox 24.1; Parallel Computing Toolbox 24.1; Partial Differential Equation Toolbox 24.1; Phased Array System Toolbox 24.1; Powertrain Blockset 24.1; Predictive Maintenance Toolbox 24.1; RF Blockset 24.1; RF PCB Toolbox 24.1; RF Toolbox 24.1; ROS Toolbox 24.1; Radar Toolbox 24.1; Reinforcement Learning Toolbox 24.1; Requirements Toolbox 24.1; Risk Management Toolbox 24.1; Robotics System Toolbox 24.1; Robust Control Toolbox 24.1; Satellite Communications Toolbox 24.1; Sensor Fusion and Tracking Toolbox 24.1; SerDes Toolbox 24.1; Signal Integrity Toolbox 24.1; Signal Processing Toolbox 24.1; SimBiology 24.1; SimEvents 24.1; Simscape 24.1; Simscape Battery 24.1; Simscape Driveline 24.1; Simscape Electrical 24.1; Simscape Fluids 24.1; Simscape Multibody 24.1; Simulink 24.1; Simulink 3D Animation 24.1; Simulink Check 24.1; Simulink Code Inspector 24.1; Simulink Coder 24.1; Simulink Compiler 24.1; Simulink Control Design 24.1; Simulink Coverage 24.1; Simulink Design Optimization 24.1; Simulink Design Verifier 24.1; Simulink Desktop Real-Time 24.1; Simulink Fault Analyzer 24.1; Simulink PLC Coder 24.1; Simulink Real-Time 24.1; Simulink Report Generator 24.1; Simulink Test 24.1; SoC Blockset 24.1; Spreadsheet Link 24.1; Stateflow 24.1; Statistical Parametric Mapping 7219; Statistics and Machine Learning Toolbox 24.1; Symbolic Math Toolbox 24.1; System Composer 24.1; System Identification Toolbox 24.1; Text Analytics Toolbox 24.1; UAV Toolbox 24.1; Vehicle Dynamics Blockset 24.1; Vehicle Network Toolbox 24.1; Vision HDL Toolbox 24.1; WLAN Toolbox 24.1; Wavelet Toolbox 24.1; Wireless HDL Toolbox 24.1; Wireless Testbench 24.1.

