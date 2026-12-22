# EEG Wire Routing

`acsPlanEegWireRouting` proposes lead routes and cup-holder notch directions
without a selection GUI. It gathers EEG leads near the posterior midline
(a heuristic for the parietal region), detouring around implants, ears,
painted exclusions, and electrode holders. It does not change the montage,
modify an existing STL, or add cable guides. Full-cap cup-holder integration
is still pending physical fit testing of the [holder coupon](fabrication.md#cup-electrode-holder-fit-coupon).

## Run From A Saved Design

Start from a final EEG/combined layout report or manufacturing/preflight report,
not an intermediate candidate layout. No populated workspace is required:

```matlab
setNHPulsePath;
wirePlan = acsPlanEegWireRouting('path/to/manufacturing_report.mat');
```

This writes `eeg_wire_routing.mat`, a JSON summary, and a QC PNG next to the
source report. The figure shows colored lead paths, notch-direction arrows,
red exclusions, and a black bundle-exit marker. The MAT contains a data-only
mesh snapshot, so inspection does not require regenerating the plan:

```matlab
acsInspectEegWireRouting('path/to/eeg_wire_routing.mat');
```

Provide exclusions explicitly if the report does not contain them. Implant
keepouts must have a valid ordered footprint and explicitly identify their
frame as `capMakerPrintMm`; unknown or mismatched geometry is rejected.

```matlab
wirePlan = acsPlanEegWireRouting('path/to/final_layout_report.mat', ...
    'skinCacheFile', 'path/to/printerBedSkinMesh.mat', ...
    'earExclusionFile', 'path/to/printerBedEarExclusions.mat', ...
    'implantExclusionFile', {'path/to/headpostKeepout.mat'}, ...
    'outputFile', 'path/to/new-plan/eeg_wire_routing.mat');
```

EEG channels are identified from saved site roles, EEG names, or names containing
`EEG`. Use `electrodeNames` to name them explicitly for other naming conventions.
All other montage sites are treated as holder obstacles. `force=true` explicitly
allows overwriting a plan; use a separate output folder to retain older plans.

## Default Behavior

- Choose a dorsal, near-midline exit approximately 30% of the scalp's
  anterior-posterior span forward from its posterior extent. This is a geometric
  heuristic, not a parietal anatomical segmentation. Prefer a connected clear
  region reachable by more leads; move away from an obstructing implant.
- Use saved anatomical axes or the scalp cache's MRI-to-print transforms.
  If neither is available, warn that print +Y/+X/+Z are assumed to mean
  anterior/right/superior. Supply explicit axes if that assumption is wrong.
- Follow shortest paths on the printable scalp edge graph, offset 3 mm along
  vertex normals. Infer notch directions from a clear tangent launch segment
  extending beyond the holder, rather than aiming directly at the bundle exit.
- Check entire line segments, not just vertices. Implant footprints are solid
  vertical keepouts: the planner cannot route over an implant merely because
  it is above its footprint. Ear spheres remain three-dimensional.
- Block painted vertices and local clearance around them on the routing layer;
  do not create a convex hull or broad projected polygon from painted points.
- Allow 1 mm extra clearance in addition to cable radius. The default wire
  diameter is **an assumed 1.2 mm**, not a Natus specification. The estimated
  bundle diameter is wire diameter times the square root of EEG channel count;
  use a measured bundle diameter when available. This bundle clearance is
  conservatively applied along every route.
- Assume the reinforced 10 mm coupon's 7.15 mm outer holder radius, 3 mm height,
  and a notch center 1.25 mm above the scalp. Adjust these for different holders,
  embedding depths, or wires. Other holders use dimensions from a manufacturing
  report when available, otherwise the same conservative default dimensions.

Routes and keepouts stay in the unlifted `capMakerPrintMm` model frame.
Manufacturing reports' whole-assembly bed translation is removed before
planning and saved separately as `manufacturingBedLiftMm`. Add that translation
only when overlaying routes on the final, lifted manufacturing assembly.

## Overrides And Failures

Less common settings live in `routingOptions`; see `help planScalpWireRoutes`.
For example, request a collector position and specify measured cable sizes:

```matlab
options = struct('exitPointMm', [0 -15 38], ...
    'wireDiameterMm', 1.2, 'bundleDiameterMm', 4, 'clearanceMm', 1);
wirePlan = acsPlanEegWireRouting('path/to/manufacturing_report.mat', ...
    'routingOptions', options, 'outputFile', 'path/to/revised/eeg_wire_routing.mat');
```

An explicit exit snaps to a clear scalp corridor within `maxExitSnapMm`
(default 10 mm); it is not accepted inside an obstacle. A blocked lead receives
`status='unroutable'`, a reason, and **no notch direction**. By default the
function saves partial diagnostics and then raises an error. Set
`failOnUnroutable=false` to return the partial plan for inspection; do not use
that plan for placement. A completely blocked graph fails before saving.

Inspect `wirePlan.routes` for channel names, world-space notch directions,
local yaw, centerlines, path lengths, and minimum obstacle clearance. The
saved options, input paths, scalp fingerprint, and mesh snapshot document
what was planned. Assumptions and fallback exclusions appear in `wirePlan.warnings`.

## Registered Projects

The optional service resolves current artifacts, discovers anatomical/implant
exclusions through layout ancestry, and registers a `nhpulse.wireRoutingPlan`:

```matlab
routingStage = nhpulseServicePlanEegWireRouting(context, ...
    struct('layout', 'combined-layout', 'scalp', 'printable-scalp'), ...
    struct('showFigures', true, 'saveFigures', true));
```

Keys are examples; use those in your run. Explicit `anatomicalExclusion` and
`implantExclusions` references override ancestry discovery. Partial plans
are never registered as accepted artifacts. Registered plans can be inspected
from the app's Artifacts table, using its tabbed results area. There is no new
interactive routing applet or automatic manufacturing-stage dependency.

## Applying Notch Directions

For developers placing cup templates, `placeElectrodeArrayOnSurface` accepts
`LeadExitDirectionsMm`, one row per holder. Apply the same site order,
surface, and placement normals used by the plan, and reject partial plans.
`ReferenceLeadExitAngleDeg` compensates for a template already rotated using
`wireExitAngleDeg`. Directions are projected into each actual holder's tangent
plane; the holder bore position and axis do not change. Calls without planned
directions preserve the original placement behavior.

## Limits And Physical Checks

This is a centerline proposal, **not a validated cable harness**. It does not
model cable packing, bend radius, strain relief, loop/rail attachment geometry,
or exact wire/scalp contact between mesh vertices. Route intersections and
shared segments are allowed because leads are intended to gather. Inspect the
paths and actual notch geometry, measure your leads, and test the printed
holder before fabrication. A coarsely meshed scalp, dense holders, or wide
keepouts can leave no graph route even if a physical route might exist.

Neatly gathered leads are a practical routing objective, not evidence of
reduced recording noise. Check noise empirically with the intended leads and
amplifier. Tests exercise segment clearance, implant detours, blocked routes,
painted exclusions, notch rotations, saved frame handling, and manifest
invalidation; they do not establish physical fit.
