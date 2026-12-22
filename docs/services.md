# Stable Pipeline Services

NHPulse service functions are the programmatic boundary shared by scripts and
the integrated application. They do not read variables from the MATLAB base
workspace. Every service receives an explicit project context, an `inputs`
struct containing registered artifact keys or handles, and a `config` struct.
Each successful service returns a `nhpulse.serviceResult` containing the
computational result and newly registered artifact handles.

## Context And Inputs

```matlab
context = nhpulseCreateProjectContext(outputRoot, 'subject01-cap-v1', ...
    'runLabel', 'Subject 01 cap, version 1', ...
    'metadata', struct('subjectId', 'subject01'));

nhpulseRecordArtifact(context.projectRoot, context.runId, 'anatomy', ...
    'nhpulse.anatomy', t1File, ...
    'runLabel', context.runLabel, 'runMetadata', context.metadata);
nhpulseRecordArtifact(context.projectRoot, context.runId, 'segmentation', ...
    'nhpulse.segmentation', maskFile, ...
    'parentKeys', {'anatomy'}, 'parentRoles', {'sourceAnatomy'});
```

Artifact keys are stable within a run. Services reject missing, stale, or
incompatible inputs before invoking an expensive engine.

## Geometry Services

```matlab
scalpStage = nhpulseServiceBuildScalp(context, ...
    struct('segmentation', 'segmentation'), struct('showFigures', true));
cropStage = nhpulseServiceCropScalp(context, ...
    struct('scalp', scalpStage.artifacts.scalp), ...
    struct('cropPlaneMode', 'autoSelect', 'showFigures', true));
exclusionStage = nhpulseServiceDefineExclusions(context, ...
    struct('scalp', cropStage.artifacts.scalp), ...
    struct('editMode', 'auto', 'showFigures', true));
```

`nhpulseServicePlaceHeadpost` consumes scalp and segmentation references and
returns placement and keepout artifacts. `inputs.source` is an optional
registered implant trace; omit it for placement by eye. Synthetic runs can
prepare a demo trace using `nhpulseServicePrepareSyntheticImplantTrace`.
That generator rejects real-subject contexts.

`nhpulseServiceBuildFitCheck` needs a scalp reference and optional anatomical
and implant exclusions. A layout is optional and supplies electrode markers
when present. It can therefore test gross cap fit before any tES solve.

`nhpulseServiceDefineFiducials` accepts a scalp artifact and either opens the
picker or saves explicitly supplied coordinates. `nhpulseServiceSelectTarget`
accepts anatomy and segmentation artifacts and either opens the target picker
or registers supplied `config.targetVoxel` coordinates (one row per target).
Reopening the picker restores registered targets belonging to the same anatomy
and segmentation; cancellation does not replace the saved selection. Interactive decisions therefore use the
same explicit service contract as automated stages.

## Modeling And Layout Services

### Prepared Real Subjects And Measured Scalp

`nhpulseImportSubjectProject` creates an independent context from prepared
`t1File` and `maskFile`, with optional `surfaceMaskFile` and `phoneScanFile`.
It validates aligned RAS millimeter volumes and makes verified input copies;
it does not segment an MRI. Use the [real-subject GUI guide](real_subject_workflow.md)
for input selection and the app-only route.

`nhpulseServicePhoneScan(context,inputs,config)` dispatches on `config.action`:

| Action | Registered inputs | Main output key |
| --- | --- | --- |
| `crop` | `scan` | `phone-head` |
| `fiducials` | `scan` | `phone-fiducials` |
| `register` | `scan`, `scalp`, `modelFiducials`, `phoneFiducials` | `phone-registration` |
| `object` | `registration` | `phone-object` |
| `warp` | `scalp`, `registration`, optional `object` | `warped-scalp` |
| `keepout` | `object`, `scalp`, `referenceScalp` | `phone-headpost-keepout` |

The scan stays fixed and the MRI scalp is warped in its pre-crop frame.
`nhpulseServiceBuildElectricalGeometry` then takes `anatomy`, `segmentation`,
`referenceScalp` (MRI full head), and `scalp` (warped full head). Optional
`implant` requires `printableScalp` to transform the implant pose. It registers
`electrical-surface-bundle` and `model-segmentation`, preserving the original
labels and inner tissue interfaces. Its result exposes `artifacts.bundle` and
`artifacts.segmentation`; use the latter as the segmentation reference for
phone-warped tES layout/solving, not the original import. The service carries
extra-tissue conductivity metadata into downstream lead-field generation.

### Initial Solve And Optimization

```matlab
layoutInputs = struct('anatomy', 'anatomy', ...
    'segmentation', 'segmentation', ...
    'scalp', cropStage.artifacts.scalp, ...
    'anatomicalExclusion', exclusionStage.artifacts.exclusions);
layoutStage = nhpulseServiceBuildCandidateLayout(context, layoutInputs, ...
    struct('nElectrodes', 16));

leadFieldStage = nhpulseServiceGenerateLeadField(context, ...
    struct('layout', layoutStage.artifacts.layout, ...
    'segmentation', 'segmentation'), ...
    struct('mode', 'roast', 'simulationTag', 'subject01_lf16'));

optimizationStage = nhpulseServiceOptimizeMontage(context, ...
    struct('leadField', leadFieldStage.artifacts.leadField, ...
    'target', 'stimulation-target', ...
    'layout', layoutStage.artifacts.layout), ...
    struct('activeElectrodeCount', 8, 'totalCurrentMa', 2));
```

The app uses `nhpulseServiceRunCandidateGrowth(context, inputs, config)` to
coordinate optional growth rounds. Inputs are registered `layout`, `segmentation`,
and `target` references, with optional `anatomicalExclusion` and an initial
`leadField`. Configuration includes `rounds`, `nNew`, `modeling` (Modeling-stage
settings), and proposal `engineOptions`. `force=false` resumes matching saved
checkpoints; `force=true` starts a separate history. Each round gets independent
layout/lead-field/montage artifacts. The controller publishes final aliases only
after completing all rounds, keeping earlier round dependencies acyclic.

Individual growth rounds use `nhpulseServiceGrowCandidateLayout`; its returned
layout handle can be passed directly to the lead-field service for the next
iteration.

`mode='dummy'` is intended only for software testing.

For an EEG-only cap, call `nhpulseServiceBuildEegLayout` with anatomy,
segmentation, scalp, and optional exclusion references. `config.nElectrodes`
sets the recording-site count. It returns a final `nhpulse.combinedLayout`
artifact with EEG-only site roles, usable directly by retention/manufacturing.
No target, candidate tES layout, lead field, or optimized montage is required.
`config.eegPlacementMode` selects `uniform`, `symmetric`, or `landmark1020`.
Anatomical modes consume `inputs.fiducials` and register that dependency; see
[EEG Placement Modes](eeg_layouts.md) for frames, labels, and adjustment limits.
For an implant-free cap, omit implant references rather than creating dummy
implant artifacts.

## Final Layout And Manufacturing

```matlab
combinedStage = nhpulseServiceBuildCombinedLayout(context, ...
    struct('layout', layoutStage.artifacts.layout, ...
    'montage', optimizationStage.artifacts.montage, ...
    'scalp', cropStage.artifacts.scalp, ...
    'anatomicalExclusion', exclusionStage.artifacts.exclusions), ...
    struct('nTes', 8, 'nEeg', 8));

retentionStage = nhpulseServicePlanRetention(context, ...
    struct('layout', combinedStage.artifacts.layout, ...
    'scalp', cropStage.artifacts.scalp, ...
    'anatomicalExclusion', exclusionStage.artifacts.exclusions), ...
    struct('editMode', 'auto'));

manufacturingStage = nhpulseServiceBuildManufacturing(context, ...
    struct('layout', combinedStage.artifacts.layout, ...
    'scalp', cropStage.artifacts.scalp, ...
    'anatomicalExclusion', exclusionStage.artifacts.exclusions, ...
    'retentionPlan', retentionStage.artifacts.retentionPlan), ...
    struct('force', false));
```

`inputs.retentionPlan` is optional for manufacturing. With
`config.retentionMode='auto'` (default), an explicitly supplied plan must be
current; omitting it builds without anchors. The app supplies only a current
plan in this mode. Set `'none'` to ignore retention inputs, or `'required'` to
reject a missing plan. Layout, scalp, and supplied exclusions must still be
current. Rebuild the final layout after changing its upstream crop/exclusions.

`nhpulseServicePlanEegWireRouting` is an optional noninteractive service taking
`inputs.layout` (combined/EEG layout or manufacturing geometry) and
`inputs.scalp`. It discovers exclusion ancestors unless explicit
`anatomicalExclusion`/`implantExclusions` references are supplied. It registers
`artifacts.plan` only when every lead has a checked route. This does not yet
change cap STLs. See [EEG Wire Routing](wire_routing.md) for defaults and replay.

Common settings have stable top-level names. Less common engine options can be
supplied in `config.engineOptions`; service-owned paths and provenance remain
under service control. Run `nhpulseTestServiceLayer` for a fast contract test.
