# Real-Subject GUI Workflow

This route starts from **prepared anatomy and an existing tissue segmentation**.
It does not convert DICOM data or perform SPM segmentation. The phone scan is
optional; MRI-only caps do not require it. Review the generated geometry before
fabrication or experimental use. Automated tests use toy data, not a validated
replacement for checking your subject's alignment and fit.

## Prepare And Import

Install dependencies as described in [Installation](installation.md). From the
new clone's root, run `setNHPulsePath`, then `nhpulseCheckDependencies`. Resolve
missing dependencies before electrical modeling. CVX setup and external solver
configuration still follow the dependency instructions; app launch does not
install or validate every library automatically.

Launch `nhpulseApp`. Choose **New project > Real subject**, or
**Project > Import real subject...**. In the dialog, select:

| Input | What To Select |
| --- | --- |
| Project data folder | A writable data folder, for example `outputs/subjects/subject01`; not the repository root. Existing input files may already be in it. |
| Subject ID / run name | An identifier and a readable name for this design. |
| Working T1 | The uncompressed `.nii` anatomy paired with your segmentation, not a different upstream MRI. |
| ROAST labels | An aligned original `.nii` with integer labels: 0 background, 1 white, 2 gray, 3 CSF, 4 bone, 5 skin, 6 air. Do not select tissue probabilities or labels already modified for a prior cap/implant. |
| Head surface mask (optional) | A matching whole-head mask, if your original scalp extraction used one. This is distinct from the multi-tissue label volume and avoids changing the starting scalp boundary. |
| Phone scan (optional) | An ASCII `.ply` mesh in **millimeters**, either raw or already cropped to the head. |

Anatomy and masks must have identical dimensions and voxel-to-world transforms,
explicit millimeter units, and prepared axis-aligned RAS orientation.
The import creates SHA-256-verified copies in `artifacts/<run-id>/inputs/`, with
short filenames and a new manifest. Source files and existing runs are not
overwritten. ROAST works beside the **copied** T1, isolating the old solve.
Keep all private MRI/scan data out of source control.

Importing does not reuse old fiducials, exclusions, transforms, or electrode
layouts. Those are selections on particular meshes and must be reviewed again.
**New run** remains the synthetic setup flow; use Import real subject to add
another independent real-subject run, or use verified project duplication when
you intend to preserve existing selections and products.

## Scalp And Scan Alignment

1. **Scalp model**: build the full-head MRI scalp. The optional head surface mask
   is used explicitly, with the original tissue labels retained for modeling.
2. **Fiducials**: mark anatomical landmarks on this MRI scalp. Missing landmarks
   can remain unselected. The default real-subject labels omit the septum.
3. **Phone scan crop**: crop away unrelated scan geometry. If you imported an
   already cropped head, turn off **Edit crop box** in this stage's Settings.
4. **Phone scan fiducials**: mark the same named landmarks on the scan. Use at
   least three non-collinear common landmarks; additional well-spread landmarks
   help constrain the alignment.
5. **Phone scan registration**: inspect the rigid alignment overlay. Scale stays
   fixed at one. The default uses fiducials without ICP; optional ICP iterations
   are available in Settings. If alignment is wrong, revise the landmarks and
   rerun registration rather than compensating with a larger warp.
6. **Phone implant exclusion (optional)**: paint visible headpost points so that
   the scalp warp does not fit onto titanium. Skip for a scan without implants.
   This is separate from the final manufacturing keepout.
7. **Phone scalp warp**: fit the MRI scalp to the registered scan. Broad spatial
   smoothing, automatic dent repair, and post-warp surface smoothing are enabled.
   The phone scan is not deformed. Inspect this QC carefully before cropping.

Stages expose common settings through **Settings...**; less common engine
options remain available in the advanced structure. The Activity tab tracks
stage execution; existing engine progress also appears in the Command Window.
Interactive selection tools remain separate windows, while QC is collected in
Results tabs.

## Cap And Electrical Model

Continue through the existing GUI stages:

1. **Printable crop**: set the future printer-bed plane. When phone-scan fitting
   is enabled, this uses the warped scalp, not the original MRI surface.
2. **Anatomical exclusions**: set ear spheres and paint facial/other invalid
   vertices. These restrict cap/electrode placement, not the full-head model.
3. **Stimulation target**: select brain voxel(s); skip for an EEG-only cap.
4. **Implants**: place the headpost. Automatic initialization can use the painted
   scan object; manual placement without a trace is also supported. Disable
   implants under Design choices for an implant-free cap.
5. **PLA fit check (optional)**: generate a quick scaffold before the full cap.
6. **Warped electrical geometry**: build the morphed whole-skin shell, preserve
   inner tissue interfaces, and compose the new label volume. If implants are
   enabled, include the placed solid titanium headpost and its conductivity.
   This can take several minutes. Inspect the label QC before solving.
7. **Candidate layout**, **Lead field and optimization**, optional
   **Iterative candidate growth**, **Final electrode layout**, optional
   **Velcro retention**, and **Manufacturing**: use the existing stage buttons.

With phone-scan fitting enabled, tES layout/modeling requires the derived
electrical labels. It cannot silently fall back to the original segmentation.
For EEG-only fabrication, the anatomical labels provide coordinate context;
electrical label rebuilding and tES solving are unnecessary.

Disabling **Use phone-scan scalp** under Design choices selects the MRI-only
route. Rebuild the crop and downstream products when switching geometry. Saved
products are retained and dependency fingerprints identify affected descendants.
Changing a selection requires rerunning stale downstream stages; it does not
automatically rebuild them.

See [Fabrication](fabrication.md) for slicing and printing after STL export.
