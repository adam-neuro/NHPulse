# Illustrated Workflow Guide

[Open the illustrated guide (PDF)](illustrated_guide.pdf).

The newer [EEG placement choices](eeg_layouts.md) and
[cup-holder coupon](fabrication.md#cup-electrode-holder-fit-coupon) are documented
separately; the compiled guide's screenshots predate these additions.

The guide shows the actual application and specialized tools using generated
synthetic inputs. It covers prepared-input import, scalp construction, model/scan
landmarks, phone-scan cropping and registration, scan-object exclusion, scalp
warping, matching electrical labels, and the cap-design route through STL export.
Linked references explain step prerequisites, optional branches, artifact
dependencies, and common settings. Use it alongside the [user manual](user_manual.md),
[application guide](application.md), and [real-subject workflow](real_subject_workflow.md).

The import/phone-scan chapters use a separate synthetic example to illustrate the
prepared-subject route. They are not extra mandatory steps in the default
`exampleWalkthrough.m`. MRI-only projects can skip measured-scan alignment, and
EEG-only projects can skip tES targeting and solving; the dependency reference
explains those choices.

**Screenshots are illustrative, not exact expected outputs.** This documentation
recipe uses replayed selections, reduced-resolution geometry, demonstration
settings, and dummy lead fields. Shapes, electrode locations, plot values, and
window appearance may differ from your walkthrough results depending on inputs,
choices, settings, software versions, and platform. A matching screenshot is not
a verification test. Use the [validation tools](validation.md) and inspect your
own geometry instead.

No real MRI, research-animal scan, or animal photograph is included. The selected
scan-object patch stands in for implant-associated observations; it does not
depict an actual titanium implant. Dummy currents are not stimulation instructions,
and the coarse manufacturing examples are not print-ready designs. Target picking,
titanium placement, and manual anchor refinement are described in the other
guides but do not yet have dedicated screenshots here.

The PDF is a reviewed documentation snapshot. Its development-only generator
and working data are maintained separately and are not needed to use NHPulse.

This snapshot was generated on December 15, 2026 using MATLAB R2024a Update 5
on Windows: 19 captured scenes and 61 pages. The complete documentation recipe
reached dual-material export; screenshot hashes and PDF cross-references were
checked, and all pages were rendered for layout review. This verifies the guide
build, not the accuracy or physical suitability of its coarse example cap.
