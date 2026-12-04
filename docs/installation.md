# Installation

This page is the reviewer-oriented setup path for NHPulse. It assumes MATLAB is
available and that the user has cloned the repository.

## Minimal Setup

Start MATLAB from the repository root:

```matlab
setNHPulsePath;
P = nhpulseConfigureLocalPaths('profile', 'syntheticMwe');
report = nhpulseCheckDependencies();
```

`setNHPulsePath` adds the repository folders, capMaker helpers, synthetic MWE
tools, and common bundled utility folders. `nhpulseConfigureLocalPaths` writes a
machine-local `local.paths.json` file, which is ignored by git. The dependency
report prints install links and config-field names for missing packages.

Do not run the smoke test until this report says the synthetic smoke test is
likely runnable. On a fresh machine, missing dependencies are expected.

After installing missing dependencies, rerun:

```matlab
setNHPulsePath;
P = nhpulseConfigureLocalPaths('profile', 'syntheticMwe');
report = nhpulseCheckDependencies();
```

Then run:

```matlab
smokeOut = nhpulseRunSyntheticSmokeTest('force', true, 'showFigures', true);
```

If you want folder and executable pickers:

```matlab
P = nhpulseConfigureLocalPaths('profile', 'syntheticMwe', 'useGui', true);
```

## Expected Local Folders

Generated products should live outside version control, normally under
`outputs/`. Real MRI data, phone/LiDAR scans, animal photos, and printer outputs
should stay in private folders or in a configured external data root.

The repository includes an empty `lib/` folder as a convenience place to unpack
local dependencies. Dependencies placed there are ignored by git. Exact folder
names are not required for common MATLAB libraries: `setNHPulsePath` searches
under `lib/` for diagnostic files such as `spm_vol.m`, `vol2mesh.m`, and
`cvx_setup.m`. For example, an SPM download named `spm12-main` can remain at
`lib/spm12-main`.

The generated `local.paths.json` may contain:

- `outputRoot`: generated synthetic examples, QC figures, lead fields, and STL
  products.
- `dataRoot`: private source data for real subjects.
- `roastWorkRoot`: scratch space for ROAST products.
- `spmPath`, `iso2meshPath`, `cvxPath`: optional external MATLAB libraries.
- `getdpExecutable`, `gmshExecutable`: solver/mesh executables for real ROAST
  lead-field runs.

You can set these values in either of two ways:

```matlab
P = nhpulseConfigureLocalPaths('profile', 'syntheticMwe', 'useGui', true);
```

or edit `local.paths.json` directly after it is created. Use full paths for
folders and executable files.

## Dependencies

### iso2mesh on Windows

Download **iso2mesh-1.9.8-win64.zip** from the
[1.9.8 platform packages](https://sourceforge.net/projects/iso2mesh/files/iso2mesh/1.9.8%20%28Pot%20Stickers%29/).
Choose that named file in the list. SourceForge's green **Download Latest
Version** button currently offers a Python `.whl` package, which is not the
MATLAB installation.

Extract the complete ZIP under `NHPulse/lib/`. Keep the MATLAB functions and
the accompanying `bin/` folder together. The actual iso2mesh root should contain
both `cgalv2m.m` and `bin/cgalmesh.exe`; an extra outer ZIP folder is harmless.
From the NHPulse root in MATLAB, run:

```matlab
setNHPulsePath;
report = nhpulseCheckDependencies();
```

If needed, select the folder containing `cgalv2m.m` as `iso2meshPath` using
`nhpulseConfigureLocalPaths('profile','syntheticMwe','useGui',true)`.
On Windows the CGAL mesher is an executable named `cgalmesh.exe`, not a
`cgalmesh.mexw64` MEX file. Older NHPulse dependency checks incorrectly expected
the latter; update NHPulse if that filename appears in a missing-binary message.

### CVX

For CVX, download `cvx.zip` or `cvx.tgz` from
[CVX Releases](https://github.com/cvxr/cvx/releases). These release bundles
include solvers and compiled MEX files. Extract the bundle into `lib/` (or
another local dependency folder), open that extracted CVX folder in MATLAB,
and run `cvx_setup`. Then return to the NHPulse repository and rerun
`setNHPulsePath` and `nhpulseCheckDependencies`. If CVX is installed elsewhere,
set `cvxPath` with the local-path configuration GUI. GitHub's source-code ZIP
is not the recommended installation bundle.

The synthetic smoke test requires MATLAB, NHPulse's bundled simple NIfTI
reader/writer, Image Processing Toolbox, and Statistics and Machine Learning
Toolbox. It is designed to run even when SPM's compiled NIfTI MEX files are
not working on a fresh Apple Silicon install. Real ROAST/SPM segmentation and
real lead-field generation still require a working SPM install; full
lead-field generation additionally requires iso2mesh/TetGen, GetDP, and often
Gmsh. Sparse optimization with CVX is optional for the public synthetic
walkthrough because the tutorial can use a development heuristic.

See [../DEPENDENCIES.md](../DEPENDENCIES.md) for install links and third-party
notices.

## macOS Quarantine

Downloaded MATLAB dependencies on macOS may contain quarantined MEX files or
non-executable helper binaries. After configuring paths, run:

```matlab
nhpulseClearMacQuarantine({'spm', 'cvx', 'iso2mesh', 'getdp'})
```

You can also pass a folder path directly. Restart MATLAB afterward. GetDP is
only needed for real ROAST finite-element solves, but it can be quarantined by
macOS in the same way as MEX dependencies.
