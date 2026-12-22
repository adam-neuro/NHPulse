# 3D Printing And Fabrication

NHPulse manufacturing steps export STL files for the cap geometry, but the STL
files still need to be sliced and printed with settings appropriate for the
printer, filament, nozzles, and laboratory workflow. This page records the
configuration that has been tested during NHPulse development and gives users a
starting point for their own validation.

## Printed Parts

The final dual-material cap export produces two coordinated STL files:

- a flexible thermoplastic elastomer (TPE) cap containing the scalp rails,
  electrode holders, and either reinforced Velcro attachment loops or legacy
  printed chin straps,
- a rigid polylactic acid (PLA) support structure that stabilizes the flexible
  cap during printing and is removed after printing.

Import the two STL files into the slicer together and preserve their relative
coordinates. They should not be auto-centered independently. Assign the PLA STL
to the rigid/support-material extruder and the TPE STL to the flexible-material
extruder.

NHPulse can also export sparse PLA-only fit-check caps. These are faster,
single-material scaffolds intended to test the overall cap shape before
committing to a full dual-material print.

## Printer Validation Ladder

Validate a new printer, material combination, or slicer profile before using
subject-specific geometry. NHPulse provides three increasingly realistic test
prints.

### 1. Material-transition coupon

The quickest test prints a short PLA square with a short TPE square directly
on top. It checks bed adhesion, extruder assignment, material switching, TPE
feeding, and adhesion of TPE to PLA while using little time or filament.

```matlab
coupon = nhpulseMakeDualMaterialPrintCoupon;
```

Import `coupon.plaStlFile` and `coupon.tpeStlFile` together, assign their
materials, merge them, and slice without independently repositioning either
part. The default coupon is 25 x 25 mm with 2 mm of each material.

### 2. Dome-and-rail coupon

The second test is a small curved triangular TPE rail network with removable
PLA underfill. It exercises curvature, rail junctions, support contact, and
support removal using the same raster fusion and underfill machinery as the
full cap.

```matlab
domeCoupon = nhpulseMakeDomeRailPrintCoupon;
```

This print takes longer and uses more material than the square coupon, but it
is a better rehearsal for the geometry and material interfaces in a real cap.

### 3. Local crop from a completed cap

When one holder, anchor, or local rail junction needs physical inspection,
crop both material STLs to one small coordinated test volume instead of
printing the whole cap:

```matlab
testCrop = nhpulseCropDualMaterialPrint(manufacturingReport, ...
    'electrodeName', 'customEEG3');
```

The source can be a manufacturing report MAT file, or a TPE STL accompanied
by the `plaFile` option. A crop may instead be centered explicitly:

```matlab
testCrop = nhpulseCropDualMaterialPrint(manufacturingReport, ...
    'centerMm', [20 -15 12], 'sizeMm', [35 35 24]);
```

Both materials are clipped by the same box and remeshed to close the cut
surfaces. By default the pair is translated together to the XY origin with its
lowest point on the printer bed; their relative registration is unchanged.
Inspect the preview and sliced layers before printing. Cropping a holder tests
local geometry and printability, but it does not reproduce the compliance or
load distribution of the full cap.

The currently recommended retention workflow uses reinforced Velcro attachment
loops around the cap edge instead of integrated printed chin straps.
`acsPlanVelcroAnchors` proposes six bilateral loop locations, lets the user
refine them on the scalp mesh, and saves an anchor plan. Pass that plan to the
final STL build with
`velcroAnchorMode='file'`, `velcroAnchorFile=velcroPlan.outputFile`, and
`strapMode='none'`. Printed chin straps remain available as a legacy option for
experiments that need them, but they require local validation for durability.
During final raster processing, NHPulse carves each loop's open slot through
any overlapping cap rails so the Velcro passage is clear in the exported TPE
STL. `velcroSlotClearanceMm` controls clearance around the nominal slot;
`velcroSlotCarve=false` disables this behavior for debugging or legacy output.
The loop and its thick attachment pad are also clipped against the scalp mesh
before fusion, leaving their inner surface flush with the modeled scalp while
allowing material to stand proud on the outside. This local operation tests
only candidate loop voxels and does not voxelize the full scalp. Set
`velcroScalpUndersideCarve=false` only to reproduce the earlier geometry.

Before fusion, manufacturing checks the full extents of holders, rails, support
struts, and retention geometry against the printer bed. It lifts the entire
assembly together when needed; individual electrodes and loops are not moved
relative to the cap. `holderMinBedClearanceMm` sets the holder margin (default
1 mm), while `tpeAssemblyBedClearanceMm` sets general assembly clearance. The
report records the translation in `tpeAssemblyBedLift.zShiftMm` and preserves
the original sites in `modelLayoutCoordinatesMm`. A site's center being above
the bed is not sufficient: tilted holder corners must clear it too.
For a cap generated by the earlier anchor-only clearance calculation, regenerate
Manufacturing with **Recompute output** enabled. Targeting, lead fields, electrode
placement, and the accepted anchor plan do not need to be repeated.

## Cup-Electrode Holder Fit Coupon

This prototype prints a TPE-only split-ring seat with an open scalp-facing
aperture, retaining lips, and a full-height lead notch:

```matlab
cupCoupon = nhpulseMakeCupElectrodeHolderCoupon;
cup10 = nhpulseMakeCupElectrodeHolderCoupon('cupDiameterMm', 10);
```

The calls write a TPE STL, preview PNG, and MAT/JSON reports under
`outputs/printerTests/cup_6mm` or `cup_10mm`. Import `cupCoupon.tpeStlFile` as TPE
and inspect sliced layers. The planar z=0 side is the nominal scalp-facing side
and print base. This holder-only coupon has no PLA support model or rails.

The [Natus Grass listing](https://natus.com/neuro/genuine-grass-reusable-cup-eeg-electrodes/)
gives nominal 6/10 mm sizes, not a full mechanical fit specification.
**The default 2 mm cup depth is a prototype assumption**, not a manufacturer
measurement. Check the actual cup's depth, rim, neck, and wire. Defaults are
0.15 mm radial clearance, 1.4 mm wall thickness, 0.25 mm retaining overlap,
0.65 mm back overlap, 0.5 mm lip height, and a 1.8 mm notch.

```matlab
cupCoupon = nhpulseMakeCupElectrodeHolderCoupon( ...
    'cupDiameterMm', 6, 'cupDepthMm', 2, ...
    'radialClearanceMm', 0.15, 'wireSlotWidthMm', 1.8, ...
    'tag', 'cup6_fit_v02');
```

Changing diameter preserves physical wall thickness and clearance, rather than
scaling everything indiscriminately. Other measured diameters are supported.
Use a new tag/output folder to retain a previous coupon; `force=true` permits
overwriting. Check insertion/removal, retention, wire clearance, and how the cup
face reaches the scalp before attaching it to a cap. The prototype is **not yet
integrated into full-cap manufacturing** pending physical fit testing; existing
exports retain their original holders. Reports record `fitValidated=false`.

### Reinforced 10 mm variant

```matlab
cup10 = nhpulseMakeCupElectrodeHolderCoupon('preset', 'reinforced10');
```

This preserves the original 10 mm coupon's **10.3 mm cavity diameter, internal
vertical profile, and notch at the cavity**. The scalp-facing aperture is 5 mm;
the outer/back aperture is 6.7 mm (2 mm smaller than its original 8.7 mm).
The upper deck is 1 mm thick instead of 0.5 mm, and sidewalls are 2 mm instead
of 1.4 mm. Overall height is 3 mm. The original prototype remains the default;
this preset writes a separate `cup_10mm_reinforced_v01` output folder.

`scalpOpeningDiameterMm` and `backOpeningDiameterMm` set apertures explicitly,
overriding the older overlap parameters. `backDeckThicknessMm` changes the deck
without shortening the cavity or changing the scalp lip. The preset retains
the original notch angle through `wireSlotReferenceDiameterMm=8.7`; changing
the aperture alone therefore does not widen the cut into the cavity.
`wireSlotWidthMm` is measured at that reference diameter; the report also gives
the resulting notch width at the cavity.

`wireExitAngleDeg` rotates the notch around the holder-local axis. It defaults
to zero (+X) and is a geometric control, **not an automatic lead-routing plan**.
It does not itself check implant/ear clearance or create cable guides. The
separate [EEG wire-routing planner](wire_routing.md) now proposes a parietal
bundle exit, obstacle-aware routes, and per-holder notch directions without
a selection GUI. Full-cap cup integration remains pending fit testing.
In a cap, a notch aimed directly toward the eventual bundle exit can still send
a lead into an implant; orientation must follow a clear route, not just a
straight line to that exit. Check clearance and noise empirically with the
actual leads and amplifier.

## Tested Hardware

The current fabrication workflow has been tested with:

- printer: LulzBot TAZ Pro with dual-extruder tool head,
- extruder 1: 2.85 mm PLA filament with a 0.4 mm nozzle,
- extruder 2: 1.75 mm NinjaTek Chinchilla TPE filament with a 0.5 mm nozzle.

This is an example configuration, not a requirement. Other printers and
materials may work, but users should expect to validate slicer settings, bed
adhesion, support removal, holder dimensions, and cap fit locally.

## Cura Slicing Workflow

The exact Cura menu labels can vary by version, but the tested workflow is:

1. Open Cura or LulzBot Cura and select the dual-extruder TAZ Pro printer
   profile.
2. Import both STL files from the same NHPulse manufacturing run.
3. Assign the PLA/support model to extruder 1.
4. Assign the TPE/cap model to extruder 2.
5. Select both imported models and merge them so they share one coordinate
   system.
6. Center the merged model on the printer bed.
7. Load the tested NHPulse Cura settings profile, if available.
8. Slice the merged model.
9. Inspect the sliced preview layer by layer, with special attention to
   electrode-holder holes, Velcro-loop slots or legacy chin straps, implant
   keepouts, and low features near the printer bed.
10. Save the G-code to disk.
11. If using the tested TAZ Pro setup and the startup wipe/home issue applies,
    run the optional G-code patcher.
12. Keep the slicer project/profile and the final G-code with the experiment
    records.

Merge the models before centering them. Centering the PLA and TPE models
independently can destroy the alignment between the flexible cap and its
support structure.

Generated subject-specific STL and G-code files should usually remain outside
git. If you want to share printer settings with other users, prefer a small
Cura profile or project-template file and avoid committing animal-specific
geometry.

The tested Cura profile and precise slicer version are not bundled with this
release. Configure and check a profile for your printer/material combination;
use the test coupons above before committing to a full cap print.

## Optional TAZ Pro G-code Patcher

The folder `printing/tazpro_dual` contains an optional Python patcher for one
TAZ Pro dual-extrusion startup problem observed during development. In that
setup, the nozzle sometimes failed to descend fully to the bed during the
startup wipe routine. The patcher writes a new `*_patched.gcode` file that:

- inserts a conservative top-of-file initialization block,
- re-homes immediately before the first `G12` wipe command,
- waits for the TPE extruder to reach print temperature before its first
  positive extrusion move.

Run it from the repository root or from any folder:

```bash
python printing/tazpro_dual/patch_tazpro_dual.py path/to/your_file.gcode
```

Keep the original G-code file and inspect the patched output in the slicer or a
G-code viewer before printing. The patcher assumes Cura-style G-code containing
a `G12` wipe command and is not a general-purpose printer repair tool.

## Print And Post-Print Checklist

Before printing:

- confirm that both extruders are assigned to the intended material,
- confirm nozzle diameters and filament diameters in the slicer,
- set the TPE extruder idler tension loose/light enough that the drive gear
  feeds the flexible filament without chewing it,
- verify that the TPE cap is not clipped by the bed or by support geometry,
- check that all electrode-holder bores remain open,
- check that Velcro loops are connected and have open slots, or that legacy
  chin straps are connected and have the expected corrugation,
- clean both nozzles so auto bed leveling can contact the bed correctly,
- apply the bed preparation used by your local protocol, such as a glue-stick
  layer for the tested TAZ Pro setup,
- prime both extruders by feeding a small amount of material,
- re-check the TPE filament after priming; if it shows bite marks or stops
  feeding, back off the idler tension and trim/re-feed the damaged segment,
- auto-home the printer before starting the job,
- keep the unpatched and patched G-code files with the print records.

After printing:

- inspect the cap before removing support material,
- remove PLA support using a locally validated process,
- follow institutional chemical-safety procedures if using alkaline PLA
  dissolution,
- test holder fit with the intended electrodes,
- perform an animal-safe fit check before experimental use.

NHPulse is research software. Printed parts are not validated medical devices,
and all animal, electrical, material, and chemical-safety procedures remain the
responsibility of the user and their institution.
