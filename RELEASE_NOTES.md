# Release Notes

## Unreleased

- Add guided New Project / New Run setup for synthetic anatomy, saved workflow
  presets, optional initial scalp construction, and independent run outputs.

- Persist project-local application settings/presets and selected subject, run,
  and workflow stage across sessions. Add an opt-out mode, safe restoration of
  missing/outdated choices, and automated reopen/project-isolation tests.

## v0.2.0-alpha

Released December 4, 2026. This alpha checkpoints the application/provenance
foundation and the cross-platform walkthrough fixes since v0.1.0-alpha.

### Application And Reproducibility

- Added `nhpulseApp` with project, subject, and run selection, workflow
  navigation, artifact status, and launchers for specialized GUIs.
- Added manifest recording, input fingerprints, dependency tracking,
  stale-artifact checks, and legacy-output discovery/import.
- Added stage service functions that accept explicit project/artifact
  references and operate without a populated MATLAB workspace.
- Added a shared settings editor with presets and advanced engine options.
  Application settings currently apply within the open session.
- Fixed candidate-layout snapshot handling and stale-status feedback during
  iterative growth. Dummy lead-field generation now uses each expanded
  layout's coordinate file rather than the initial candidate file.

### Installation And Interaction

- Expanded dependency discovery, local-path configuration, executable-path
  setup, and macOS quarantine guidance.
- Updated CVX download guidance to GitHub release bundles and iso2mesh
  guidance to platform-specific MATLAB packages. Fixed Windows detection of
  `cgalmesh.exe`.
- Added shared figure launchers that fit new windows to the display while
  leaving subsequent user movement, resizing, and maximizing unrestricted.
- Improved exclusion painting with explicit Paint/Erase modes and right-drag
  rotation, and added drag rotation to headpost placement.
- Made multiline status/help areas scrollable in the placement, crop,
  fiducial, repair, and inspection tools.
- Added visible Done/Accept confirmation in selection windows. Acceptance is
  acknowledged separately from subsequent file saving and processing.

### Manufacturing And Documentation

- Made reinforced Velcro attachment loops the recommended retention workflow;
  printed chin straps remain a legacy option.
- Added loop-slot carving and scalp-facing attachment-pad clearance.
- Added quick PLA/TPE material-transition and curved rail/support coupons,
  plus coordinated local cap crops for targeted test printing.
- Expanded installation, walkthrough, application, API, fabrication, and
  troubleshooting documentation, including the synthetic head/hardware scale
  mismatch, author information, and NIH BRAIN Initiative support.
- Added automated checks for manifests, services, application population,
  figure placement, scrollable panels, acceptance feedback, manufacturing
  coupons, and dummy growth coordinate files.
- Added `nhpulseLogValidation` to verify walkthrough products and append dated
  environment/test records to the validation document.

### Validation And Remaining Work

The maintainer reports completed fresh-install walkthroughs on two Macs and
a Windows machine. The latest Windows walkthrough completed through final
dual-material STL export using dummy lead fields after the reported issues
were fixed. Earlier testing also exercised real ROAST/GetDP solves on macOS;
this does not establish a complete platform/version test matrix. Detailed
machine records can now be captured with `nhpulseLogValidation`.

The application is still a partial front end: the script walkthrough remains
the complete public workflow. Persistent application settings, guided project
creation, execution controls for the remaining stages, long-operation
progress/recovery, and a tabbed results area remain planned. Product checks
do not establish scientific accuracy or physical fit. See
[the roadmap](docs/roadmap.md) and [validation guide](docs/validation.md).

## v0.1.0-alpha

First public alpha release of NHPulse.

Highlights:

- Bundled a modified ROAST/capMaker research workflow for NHP EEG/tES cap
  design.
- Added synthetic ROAST-ready data generation for public testing.
- Added a documented end-to-end `exampleWalkthrough.m` that reaches fit-check
  and dual-material STL export.
- Added setup helpers for MATLAB path configuration and machine-local paths.
- Added dependency reporting and macOS quarantine helper utilities.
- Added support for optional real ROAST/GetDP lead-field solves on the
  synthetic walkthrough.

Known limitations:

- The public workflow is still script/cell based rather than a comprehensive
  GUI.
- Full real-subject workflows remain active research code and require careful
  QC at each step.
- Automated tests are limited; the synthetic walkthrough plus verification
  helper are the current reviewer-facing validation path.
