# API Reference

This is a high-level map of the public-facing functions most useful to new
users. MATLAB help text in each function remains the authoritative interface
description.

## Setup And Configuration

- `setNHPulsePath`: configure paths and optionally save them across sessions.
- `nhpulseConfigureLocalPaths`: create or update `local.paths.json`.
- `nhpulseCheckDependencies`: print dependency availability and install links.
- `nhpulseClearMacQuarantine`: clear macOS quarantine attributes on configured
  dependencies.
- `nhpulseExampleConfig`: return named synthetic walkthrough presets.

## Synthetic MWE

- `nhpulseRunTests`: run fast, graphics, or integration checks with optional
  JSON/JUnit reports; see [Automated Tests And CI](testing.md).
- `nhpulseTestCatalog`: list registered checks, suites, and prerequisites.
- `nhpulseMakeCupElectrodeHolderCoupon`: export a TPE-only cup-holder fit
  prototype, defaulting to a nominal 6 mm cup; see [Fabrication](fabrication.md).
- `nhpulseCreateSyntheticRoastReadyData`: generate synthetic T1, hard-label
  mask, fiducials, and scan-like geometry.
- `nhpulseCreateSyntheticHeadpostTrace`: create a toy headpost trace.
- `nhpulseRunSyntheticSmokeTest`: quick synthetic installation smoke test.
- `nhpulseVerifySyntheticWalkthrough`: verify products from the full synthetic
  walkthrough.

## Projects And Provenance

- `nhpulseImportSubjectProject`: validate and copy prepared real-subject inputs
  into an independent registered run; the app exposes this through Import real subject.
- `nhpulseServicePhoneScan`: prepare scans, select scan fiducials/objects,
  register, and warp through explicit artifact references.
- `nhpulseServiceBuildElectricalGeometry`: compose ROAST labels from the warped
  full-head scalp and optional titanium placement, preserving the original labels.

- `acsDataOnlyReport`: recursively strip live graphics/UI handles from a report
  copy before saving; preserve scientific arrays, meshes, transforms, and paths.
- `acsLoadDataReport`: read trusted report data and discard returned UI handles.
  Legacy serialized figures may open during loading; new reports must be saved
  through `acsDataOnlyReport` to prevent this.

- `nhpulseApp`: create synthetic projects/runs or import prepared real subjects, execute supported stages,
  inspect artifact status, and collect QC results in tabs.
- `nhpulseAppSession`: load/save project-local settings and navigation state.
- `nhpulseOperation`, `nhpulseLastOperation`: track stage phases, cooperative
  cancellation, and data-only local journals for an explicit run.
- `nhpulseStageImpact`: preview registered downstream dependencies without
  modifying scientific artifacts.
- `nhpulseStageSettings`, `nhpulseResolveStageSettings`, and
  `nhpulseEditStageSettings`: define, resolve, and edit shared stage settings.
- `nhpulseResultsPanel`: reusable tabbed QC host with popout and clear actions.
- `acsQcFigure` and `nhpulseDeferQcFigures`: opt-in hidden QC construction
  during app actions, without hiding selection tools or changing standalone use.
- `nhpulseArtifactTypes`: inspect or extend the artifact hierarchy.
- `nhpulseOpenProject`: load all run manifests and inventory recognizable
  unregistered outputs without modifying them.
- `nhpulseProjectStatus`: report current, stale, missing, incompatible, and
  unregistered artifacts in one table.
- `nhpulseDiscoverLegacyArtifacts`: perform the read-only legacy output scan.
- `nhpulseImportLegacyArtifacts`: preview or explicitly register selected
  legacy files in place; dry-run mode is the default.
- `nhpulseCreateManifest`, `nhpulseRegisterArtifact`, and
  `nhpulseSaveManifest`: record a new run and its dependency edges.
- `nhpulseCheckManifest`: validate files, fingerprints, dependency freshness,
  cycles, and known artifact-type relationships.
- `nhpulseVerifyRun`: verify a completed manifest-backed cap and its accepted
  ancestry, including saved lead-field products and mode; supports real subjects.
- `nhpulseLogValidation`: verify the selected app run and append a local
  environment/test record to `docs/validation.md`; no arguments required.

## Stable Pipeline Services

EEG-only and combined-layout services accept `eegPlacementMode` to select
uniform, strict paired, or landmark-inspired placement. Anatomical modes use
a registered fiducial input; see [EEG Placement Modes](eeg_layouts.md).

Project lifecycle tools are described in [Cleanup And Quarantine](cleanup.md):
`nhpulsePlanCleanup`, `nhpulsePreviewCleanup`, `nhpulseQuarantine`,
`nhpulsePlanQuarantineAction`, `nhpulseRestoreQuarantine`,
`nhpulsePurgeQuarantine`, `nhpulseListQuarantine`, `nhpulseQuarantineManager`,
`nhpulsePlanQuarantineBatch`, `nhpulseExecuteQuarantineBatch`,
`nhpulsePlanProjectMove`, and `nhpulseMoveProject`. Planning/preview are read-only;
mutation functions require explicit confirmation. `nhpulseClearMacQuarantine`
is unrelated: it clears operating-system download attributes on dependencies.

- `nhpulseCreateProjectContext`: identify one project root and run manifest.
- `nhpulseResolveArtifact`: resolve and validate an artifact key or handle.
- `nhpulseServiceBuildScalp`, `nhpulseServiceCropScalp`, and
  `nhpulseServiceDefineExclusions`: prepare printable subject geometry.
- `nhpulseServicePlaceHeadpost`: place/register a headpost and its keepout,
  with or without a trace.
- `nhpulseServicePrepareSyntheticImplantTrace`: prepare/reuse a demo trace
  only for a registered synthetic run.
- `nhpulseServiceBuildFitCheck`: export/register a sparse PLA fit-check cap;
  an electrode layout is optional.
- `nhpulseServiceDefineFiducials` and `nhpulseServiceSelectTarget`: register
  spatial landmarks and the brain target consumed by later stages.
- `nhpulseServiceBuildCandidateLayout`, `nhpulseServiceGenerateLeadField`, and
  `nhpulseServiceOptimizeMontage`: perform registered targeting stages.
- `nhpulseServiceGrowCandidateLayout`: propose/register an expanded candidate
  layout from the current sparse solution.
- `nhpulseServiceBuildCombinedLayout`, `nhpulseServicePlanRetention`, and
  `nhpulseServiceBuildManufacturing`: produce the final layout and STLs.
- `nhpulseServiceBuildEegLayout`: build a final EEG-only layout without tES
  targeting or lead fields.
- `nhpulseServicePlanEegWireRouting`: register noninteractive lead routes and
  cup-notch directions with scalp/layout/keepout dependencies; see
  [EEG Wire Routing](wire_routing.md).
- `acsPlanEegWireRouting` and `acsInspectEegWireRouting`: plan from a saved
  final layout or manufacturing report, then replay its QC without recomputing.

See [Stable Pipeline Services](services.md) for the service contract and call
sequence.

## Scalp And Registration

- `acsBuildRoastScalpSkinCache`: build a capMaker-compatible scalp cache from
  ROAST labels.
- `acsCropWarpedSkinCacheToPrinterBed`: crop a full-head scalp into printer-bed
  coordinates.
- `acsRegisterPhoneScanToCapMakerFrame`: register phone/PLY scans to the MRI
  or capMaker frame.
- `acsWarpScalpSurfaceToPhoneScan`: warp a scalp surface to phone-scan data.
- `acsSelectModelFiducials`, `acsSelectPhoneScanFiducials`: fiducial pickers.

## Exclusions And Implants

- `acsSelectEarExclusionSpheres`: define ears and painted vertex exclusions.
- `acsPlanHeadpostPlacement`: place and refine a simplified headpost mesh.
- `acsMakeHeadpostExclusionFromPlacement`: derive a tight cap keepout from a
  placed headpost.
- `acsPlanChamberPlacement`: plan cylindrical recording chamber placement.

## Layout And Modeling

- `acsMakeRoastCapMakerLayout`: place initial capMaker/ROAST custom locations.
- `acsGenerateRoastLeadField`: run ROAST lead-field generation for a layout.
- `acsGenerateDummyRoastLeadField`: create development-only dummy lead fields.
- `acsOptimizeSparseRoastLeadField`: select a sparse active tES montage.
- `acsProposeRoastCandidateGrowth`: propose new candidate sites with surrogate
  prediction and UCB-style acquisition.
- `acsAssembleTesEegCapMakerLayout`: interleave EEG electrodes around selected
  tES sites.
- `acsBuildTesToEegTransferMatrix`: perform and cache the independent direct
  solves that map fixed-layout tES currents to referenced EEG voltages.
- `acsOptimizeOrthogonalTesEegTopography`: find a current-balanced active
  control whose predicted EEG artifact is orthogonal to the target-optimized
  stimulus under matched current limits.
- `acsPrepareTesEegContrastProtocol`: resolve a finalized cap by tag from a
  clean workspace and export target-optimized and EEG-orthogonal signed
  current vectors in a stable MAT/CSV protocol.
- `acsShowTesStimulationParameters`: reload a saved sparse/layout/manufacturing
  product and display the final tES current recipe, with optional replay of
  saved electric-field and EEG topography figures.

## Manufacturing And QC

- `acsBuildCapMakerFitCheckStl`: create a sparse PLA fit-check scaffold.
- `acsPlanVelcroAnchors`: propose and refine six Velcro-loop attachment
  anchors around the cap edge.
- `acsBuildCapMakerManufacturingStl`: export dual-material cap STL products.
- `nhpulseMakeDualMaterialPrintCoupon`: export a fast stacked PLA/TPE printer
  calibration coupon.
- `nhpulseMakeDomeRailPrintCoupon`: export a curved TPE rail network with PLA
  underfill as a cap-like printer test.
- `nhpulseCropDualMaterialPrint`: crop coordinated PLA/TPE cap STLs around an
  electrode or explicit local box for a targeted physical test.
- `acsInspectCapMakerManufacturingGeometry`: inspect scalp/cap/electrode
  geometry and orientation diagnostics.
- `acsPreviewChinStrapGeometry`: interactively preview chin strap parameters.
