# User Manual

For EEG-only or combined-cap coverage, see [EEG Placement Modes](eeg_layouts.md):
uniform sampling, strict bilateral pairing, or a landmark-based 10-20-inspired
template. A standalone [cup-holder fit coupon](fabrication.md#cup-electrode-holder-fit-coupon)
is available for testing nominal 6/10 mm EEG cups before cap integration.

NHPulse offers an application and a scripted MATLAB walkthrough backed by the
same stage services. New users can create a synthetic project in `nhpulseApp`
and proceed to final cap STLs through the GUI, or use `exampleWalkthrough.m`
to inspect and customize the underlying calls. Both routes record artifacts
in run manifests. The application is still research-software alpha; its
guided setup supports synthetic inputs and import of prepared real-subject
anatomy/labels, with optional phone-scan alignment and scalp warping. DICOM
conversion and fresh SPM segmentation remain preparation steps outside the app.

The [illustrated workflow guide](illustrated_guide.md) adds screenshots of the
actual app and selection tools. Its synthetic results are illustrative and may
differ in their details from the scripted walkthrough or your own project.

## Core Idea

The package keeps one capMaker-compatible scalp surface as the manufacturing
geometry, uses ROAST-compatible tissue and lead-field products for electrical
modeling, and records the transformations/exclusions needed to keep implants,
ears, face regions, and printer-bed constraints consistent.

## Physical Design Mental Model

The practical object being designed is a flexible cap that sits on the dorsal
scalp. The cap is manufactured in printer-bed coordinates: the crop plane is
treated as the printer bed (`Z=0`), and cap rails/electrode holders are built
over scalp vertices above that plane. The software then keeps cap geometry away
from the cropped edge by configurable margins and applies additional local
exclusions for ears, face, implants, straps, or other regions.

A useful way to think about the early workflow is:

1. decide which part of the head can plausibly be covered by a cap,
2. remove local regions that should not receive cap material,
3. place or localize any implants so the cap avoids them,
4. choose legal electrode locations on the remaining scalp,
5. for tES designs, model the electrical consequences of candidate locations,
6. export geometry that can actually be printed and inspected.

The [illustrated guide](illustrated_guide.md) shows the crop, exclusions, and
final dual-material preview so you can relate early geometry choices to the
object being fabricated.

## Public Tutorial Workflow

The supported public tutorial is:

```matlab
setNHPulsePath;
P = nhpulseConfigureLocalPaths('profile', 'syntheticMwe');
cfg = nhpulseExampleConfig('syntheticReviewer');
```

Then run [../exampleWalkthrough.m](../exampleWalkthrough.m) cell by cell.

### Application Alternative

After the dependency check, run `nhpulseApp(P.outputRoot)` and choose **New
project**. Use a new/empty folder and keep initial scalp construction enabled.
This supplies anatomy and scalp artifacts before the manual design stages.
For the standard combined demo, proceed through these stages:

| Stage | Decision or output |
| --- | --- |
| Design choices | Combined tES/EEG or EEG-only; include implants only when relevant. |
| Printable crop | Define the cap footprint and printer-bed frame. |
| Anatomical exclusions | Keep cap components away from ears and painted face regions. |
| Fiducials | Identify landmarks for spatial alignment; not a requirement for every design. |
| Stimulation target | Select a brain target for the tES branch. |
| Implants | Place a headpost from the demo trace, an imported trace, or by eye. |
| PLA fit check | Generate/review a quick scaffold; no electrode layout is needed yet. |
| Candidate layout | Generate the starting tES candidates on permitted scalp. |
| Lead field and optimization | Choose dummy testing or physical ROAST solves, then optimize currents. |
| Iterative candidate growth (optional) | Add candidates and repeat solving/optimization, with per-round checkpoints. |
| Final electrode layout | Add recording sites around the selected tES montage, or build EEG-only sites. |
| Velcro retention | Refine attachment loops on the rail network. |
| Manufacturing | Generate TPE/PLA STLs; inspect saved geometry separately. |

Use each stage's **Settings** button before launching it. The form scrolls,
and Apply/Cancel stay in a fixed footer. Settings and selected subject/run/stage
are restored when the project reopens. Stage settings belong independently to
each run; changing defaults affects future launches, not saved products.

Ordinary QC plots are collected in **Results**, labeled by run and stage.
They retain plot data and 3D inspection controls. Selection tools and viewers
with specialized controls remain separate windows. Open a result in its own
window to keep it for comparison before rerunning a stage; otherwise a named
plot from the same run/stage is replaced. Tabs are temporary UI state, while
saved reports and manifests remain the record of the design.

Routine launch confirmations can be disabled using their checkbox and restored
under Design choices. This does not disable stale-input checks or errors.
See [Application](application.md) for execution, replay, and QC details.

### Optional Branches

An EEG-only cap needs scalp coverage and manufacturing exclusions, not brain
targets or lead fields. Select `eegOnly` in Design choices; targeting stages
become **Not applicable**. An implant-free cap can disable **Include implants**
and omit headpost placement entirely. Existing implant artifacts are retained
but not passed to subsequent app layout/retention launches. Rebuild downstream
products after changing those choices; an old STL is not rewritten by changing
settings. Irrelevant stages are not yet hidden from the list.

The app includes an optional iterative candidate-growth stage after the initial
solve. It adds candidates and repeats lead-field solving and optimization,
with settings shared with Modeling and checkpoints between phases. The
walkthrough and growth services also support multiple candidate-growth
rounds. The real-subject route also exposes phone-scan crop, paired fiducials,
rigid registration, scalp warping, and reconstruction of matching electrical
labels. Digitizer-specific processing and some advanced exports remain
service/script workflows.

## Real Subject Workflow

For an app-only route starting with prepared MRI/labels and an optional phone
scan, follow the [real-subject GUI workflow](real_subject_workflow.md).

A real subject workflow typically replaces the synthetic inputs with:

- subject MRI or ROAST-ready NIfTI/mask products,
- model fiducials selected on the scalp/head surface,
- optional phone/LiDAR scan or digitizer traces for scalp/headpost localization,
- optional chamber planning and implant keepouts,
- subject-specific electrode count, target voxel, and manufacturing settings.

The high-level sequence remains:

1. Prepare anatomy and tissue labels.
2. Build or update the scalp surface.
3. Crop into printer-bed coordinates.
4. Define ear, painted, face, strap, and implant exclusions.
5. Create initial tES candidates.
6. Generate or reuse physical ROAST lead fields for tES designs.
7. Optimize sparse tES montage.
8. Grow candidates iteratively if needed.
9. Add EEG electrodes over the remaining valid scalp.
10. Review the selected tES current recipe.
11. Inspect manufacturing geometry.
12. Export fit-check or final cap STLs.

## Interactive Steps

Several functions open MATLAB figures for user selection or refinement:

- fiducial selection,
- crop-plane selection,
- ear/painted exclusion selection,
- target voxel selection,
- headpost or chamber placement,
- Velcro attachment-loop placement.

Most of these write MAT files so a later run can reuse saved decisions. When
debugging a replay, prefer `force=false` after the first successful pass.

### Crop-Plane Selection

The crop-plane GUI asks where the printable cap footprint should end. The goal
is not to preserve the entire head mesh. For an EEG/tES cap, include the
top-level scalp that should receive cap mesh and exclude lower face/neck
regions. Later exclusions handle ears, face patches, implants, and other local
keepouts.

### Ear And Painted Exclusions

Ear exclusions keep cap rails and electrode holders away from ears. Painted
vertices mark additional local areas, such as face or eyelid regions, that
survived the crop but should not be used as electrode sites or rail endpoints.

Select Painted exclusion from the tool menu (or press F), then left-drag to
paint. Select Erase painted exclusion (or press E) and left-drag to erase.
Right-drag rotates in every tool mode. Ctrl-left-click can be reported as a
right-click by MATLAB, so use the explicit Erase mode. The mouse wheel or I/O
keys adjust brush radius. In either ear-sphere mode, Shift-click moves the
active sphere center. The status list can be scrolled to view all details.

### Implant Placement

Neurophysiology animals often have titanium headposts, chambers, or other
cranial implants. Implant placement utilities help the user represent those
objects on the head model. The resulting geometry can be used to avoid building
cap material over exposed implants and, for some workflows, to include implant
conductivity in electrical models.

A headpost trace is an initialization aid, not a required measurement. Manual
placement starts from a dorsal pose or an accepted saved pose and can be
refined by eye. Imported trace coordinates must be in the documented scalp
frame, or first transformed into it. The app's automatic circular trace is
for synthetic examples only. Omit the implant branch for animals without
implants; do not create a placeholder implant just to continue the workflow.

### Velcro Attachment Loops

The recommended retention workflow uses external hook-and-loop straps threaded
through reinforced printed loops. `acsPlanVelcroAnchors` proposes six lateral
anchor loops: caudolateral, preauricular, and rostrolateral on each side. The
GUI opens with automatic placements and lets the user shift-click visible scalp
vertices to move the active loop. The saved MAT plan can be reused during final
STL export.

Saved anchor plans are reused only when the same output file is requested, the
source mesh fingerprint still matches, and `force=false`. To revise a saved
plan, keep the same output file and use `editMode='always'`. If the output tag
or source mesh changes, NHPulse deliberately falls back to a fresh automatic
proposal so stale anchor coordinates are not silently applied to a different
cap.

### Target Selection

The target-voxel picker selects the brain location that tES optimization should
attempt to stimulate. For real studies this target may come from MRI anatomy,
atlas coordinates, functional data, or planned recording trajectories.

## Fit-Check Before Final Manufacturing

For new subjects or newly warped scalp surfaces, a sparse PLA fit-check cap is
often faster and safer than jumping directly to a full dual-material print. The
fit-check scaffold exercises the same crop/exclusion geometry while avoiding
the longer PLA/TPE manufacturing path.

Before a full dual-material cap, the recommended printer-validation sequence
is a small PLA-to-TPE transition coupon, a curved dome-and-rail coupon, and, if
needed, a local dual-material crop around a holder or anchor from the actual
cap design. These are generated by `nhpulseMakeDualMaterialPrintCoupon`,
`nhpulseMakeDomeRailPrintCoupon`, and `nhpulseCropDualMaterialPrint`. See
[3D Printing And Fabrication](fabrication.md) for commands and interpretation.

## Final Fabrication

The final manufacturing step exports coordinated TPE and PLA STL files. Slice
them as one merged dual-extrusion model so the flexible cap and rigid support
remain aligned. The tested development setup used a LulzBot TAZ Pro with PLA in
extruder 1 and NinjaTek Chinchilla TPE in extruder 2. The TPE extruder idler
tension should be loose enough that the drive gear feeds the flexible filament
without chewing it. See [3D Printing And Fabrication](fabrication.md) for
slicing, print-preparation, support-removal, and optional G-code patching notes.

To use the recommended Velcro-loop workflow, create a loop plan with
`acsPlanVelcroAnchors`, then call
`acsBuildCapMakerManufacturingStl` with `strapMode='none'`,
`velcroAnchorMode='file'`, and `velcroAnchorFile` set to the saved plan.
Printed chin straps remain available as a legacy option when explicitly
requested.

## Lead-Field Modes

The application and public walkthrough support two lead-field modes:

- `dummy`: fast software check; not physically meaningful.
- `roast`: real ROAST/GetDP finite-element solve on the synthetic head.

Real experiments should use real ROAST/GetDP lead fields for final modeling and
should treat dummy lead fields only as development plumbing.

App modeling defaults to dummy mode. A ROAST solve must be selected explicitly
in Settings. Long operations currently run synchronously and report progress
in the MATLAB command window and app **Activity** tab. Activity includes elapsed
time, error journals, and cooperative cancellation at phase checkpoints. An
external mesher/solver must return before cancellation can take effect.
A successful lead field is registered before
optimization, allowing compatible reuse after an optimization failure; this
is not a general pause/resume facility for every interrupted ROAST operation.

After a sparse solve, `acsShowTesStimulationParameters` can reload a saved
sparse result, combined layout, or manufacturing report and display the tES
currents to apply at each channel. When matching ROAST or EEG-prediction
products exist, the same utility can replay the corresponding field and
topography figures.

## FieldTrip EEG Topography Layouts

For preliminary EEG analysis in FieldTrip, use `acsMakeFieldTripLayout` to
convert a finalized NHPulse/capMaker layout into FieldTrip's 2-D layout
structure:

```matlab
ftLayout = acsMakeFieldTripLayout('your_cap_design_tag');

cfg = [];
cfg.layout = ftLayout.layout;
ft_topoplotER(cfg, timelock);
```

By default the adapter keeps EEG channels when they can be identified and
renames labels such as `customEEG1` to `EEG1`. Use
`'labelMode','raw'` if your FieldTrip data still uses the original NHPulse
channel names. Prefer a saved `*_report.mat` layout product or cap-design tag
over a raw ROAST `customLocations` text file because the MAT report preserves
the capMaker print-frame coordinates and EEG/tES roles.

## Data Hygiene

Do not commit real MRI data, phone/LiDAR scans, animal photographs, lead-field
results, STL/G-code products, or local path files. The `.gitignore` is set up
to keep these products out of the public repository.
