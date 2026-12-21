# EEG Placement Modes

Choose **eegOnly** under **Design choices** for a recording-only cap, then select
count/mode under **Final electrode layout > Settings**. The same modes can add
EEG around an accepted tES montage, without moving tES sites. Ear spheres,
painted vertices, implant keepouts, tES separation, and crop margins still apply.
After a change, rebuild the final layout and downstream cap, with **Recompute
output** enabled to replace saved products. Anatomy need not be rebuilt.

## Uniform Coverage

`uniform` uses surface Voronoi refinement with cell-area and nearest-neighbor
spacing criteria. It can sample asymmetrically, needs no fiducials, and assigns
no anatomical names. This is the default in final-layout settings.

## Symmetric Coverage

`symmetric` selects and jointly refines bilateral pairs. Both sites must be
legal. **Maximum mirror mismatch** bounds the distance between a reflected site
and its surface-constrained partner (default 1.5 mm). Actual residuals are saved;
exact reflection can be incompatible with an asymmetric head.

If enough pairs cannot be placed, generation fails; no unpaired lateral sites
are added as a fallback. **Midline contacts** defaults to `-1`, meaning zero for
even counts and one for odd counts. An explicit nonnegative count is allowed;
the remaining count must be even. Midline sites occupy an anatomical band
(advanced `midlineToleranceMm`, default 1.5 mm). Spacing is approximate, not a
guaranteed global optimum.

## Landmark-Based, 10-20-Inspired

`landmark1020` uses proportional nasion-to-crown-to-inion and transverse surface
arcs on the full-head reference, then snaps named sites to distinct legal
vertices on the printable scalp. The template supports:

`Fp1, Fp2, F7, F3, Fz, F4, F8, T7, C3, Cz, C4, T8, P7, P3, Pz, P4, P8, O1, O2`.

This is a geometry-based **macaque adaptation**, not a certified human 10-20
implementation, atlas registration, or evidence of cortical homology. Human
placement uses [anatomical landmarks and proportional measurements](https://www.fieldtriptoolbox.org/faq/how_should_i_report_the_positions_of_the_fiducial_points_on_the_head/).
Inspect the template and all adjustments for the subject.

Leave **10-20-inspired site labels** blank for a count-dependent subset, or
enter `F3,F4,C3,C4,P3,P4,Fz,Cz`, for example. The length must match **EEG contacts**.
Automatic subsets prioritize central pairs and midline sites according to count;
they are not a unique standard reduced montage. More than 19 sites needs another
mode. The template uses five anterior/posterior fractions and transverse row arcs.

`targetDiagnostics.landmarkIdealCoordinatesMm` and `landmarkDisplacementMm`
record initial coordinates and adjustments. Movements over 3 mm warn; the default
maximum permitted movement is 10 mm. That maximum is a rejection threshold, not
a recommended acceptable error. Choose a different subset or deliberately revise
the limit when a named site is cropped/excluded. This mode does not additionally
enforce bilateral pairing after adjustment; choose `symmetric` when pairing is
the primary requirement.

Channel IDs remain `customEEG1`, etc., for hardware compatibility. Ordered
anatomical labels are saved as `eegSiteLabels` and shown alongside IDs in QC.
Do not relabel acquisition channels by guessing from their order.

## Frames And Dependencies

Both anatomical modes require **Nas, Ini, Lpa, Rpa** in **Fiducials**: nasion,
inion, and left/right preauricular points. Septum is not needed. The services
transform landmarks through source/destination scalp metadata; an unknown frame
or missing transform fails rather than assuming printer axes.

Anterior/posterior and ear landmarks define the plane. The full-head reference
retained in the cropped cache supplies the template arcs; cropping does not
redefine anatomical landmarks. Saved fiducials become parents of anatomical
layouts. Editing them invalidates dependent layouts/caps, not uniform layouts
that did not use them. Mode and adjustment/mismatch diagnostics are saved.

## Service Calls

```matlab
config = struct('nElectrodes', 8, 'eegPlacementMode', 'symmetric', ...
    'symmetryToleranceMm', 1.5, 'force', true);
% inputs: anatomy, segmentation, scalp, fiducials for anatomical modes;
% optional anatomicalExclusion and implantExclusions.
output = nhpulseServiceBuildEegLayout(context, inputs, config);
```

For the template, use `eegPlacementMode='landmark1020'`, optionally
`eeg1020Labels` and `maxLandmarkDisplacementMm`. Combined-layout services accept
the same settings plus existing tES inputs. Advanced EEG-only settings go in
`engineOptions.targetOptions`; combined settings in `engineOptions.eegTargetOptions`,
for example `eegRefineIterations` or `midlineToleranceMm`.

Direct geometry calls can provide `anatomicalLandmarksMm` in the mesh frame;
paired sampling also accepts `symmetryPlanePointMm`/`symmetryPlaneNormalMm`.
Never pass untransformed MRI points as print coordinates. Calls without
`eegPlacementMode` retain legacy behavior; the old `preferSymmetry` remains a
soft preference in `surfaceGeodesic`, not strict pairing. Layout modes do not
change holder geometry.
