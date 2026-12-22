# Automated Tests And CI

## One Command

From the repository root in MATLAB:

```matlab
report = nhpulseRunTests;
```

The default **fast** suite does not require SPM, CVX, GetDP, subject data, or
interactive figures. It checks provenance and stale-input detection, explicit
artifact resolution, service interfaces, settings, surface picking, operation
cancellation, ROAST tag handling, dependency inventory, validation logging, and
the test runner itself. Cup-holder checks verify closed, consistently wound
solids, size parameters, a clear lead notch, and STL round trips. EEG service
fixtures verify landmark frame conversion and dependency invalidation.
Wire-routing checks exercise whole-segment clearance, implant detours, blocked
leads, painted exclusions, compensated notch rotations, bed-lift alignment,
data-only saves, and registered keepout invalidation. These are centerline and
bookkeeping checks, not physical cable-harness validation.
ROAST calls in this suite use test doubles, not numerical field solves.
Tests create disposable temporary fixtures, not products in an
existing project. The runner restores the MATLAB path, working folder, and
random-number state after each check.

A failed assertion, exception, missing prerequisite, or `passed=false` result
counts as a failure. The runner continues through the selected checks and then
throws an error if any failed. It does not silently skip missing dependencies.

To keep machine-readable reports and per-test command output:

```matlab
report = nhpulseRunTests('outputDir', fullfile(pwd, 'test-results', 'local'));
```

This writes `results.json`, `junit.xml`, and numbered `.log` files before raising
the final failure error. `test-results/` is git-ignored. Reusing an output folder
overwrites matching reports, so use separate folders to retain earlier runs.
For interactive diagnosis, add `'throwOnFailure',false` and inspect
`report.results`; automation should keep the default failure behavior.

## Extended Suites

`nhpulseTestEegPlacementModes` checks legal sites, strict-pair rejection, midline
contacts, rotation of the anatomical frame, and landmark-template diagnostics
on a synthetic surface. These geometry tests do not establish anatomical
homology, recording quality, or physical electrode fit.

```matlab
nhpulseRunTests('suite', 'all', 'listOnly', true); % inventory only
nhpulseRunTests('suite', 'graphics');
nhpulseRunTests('suite', 'integration');
```

| Suite | Scope | Environment |
| --- | --- | --- |
| `fast` | Dependency-light interfaces and bookkeeping | MATLAB with its JVM; no external libraries or display interaction |
| `graphics` | App lifecycle, settings/results panels, window sizing, storage/cleanup tools | MATLAB with a working graphical display; some tests create windows briefly |
| `integration` | Generated anatomy, import/warping, dummy solving/growth, layout assembly, manufacturing and printer coupons | Configured SPM, Image Processing Toolbox, Statistics and Machine Learning Toolbox; the orthogonal-topography check also requires Optimization Toolbox (`linprog`); some tests use GUI components |
| `all` | All registered checks | Requirements of all three suites |

For the integration suite, configure dependencies with `setNHPulsePath` and
`nhpulseConfigureLocalPaths` first. The runner preserves that configuration; it
does not install packages. See [Dependencies](../DEPENDENCIES.md). Integration
tests include coarse-resolution TPE/PLA export and dummy iterative growth, but
do not run real GetDP solves. They do not certify electric-field accuracy,
physical fit, printer settings, or stimulation safety.

Run a particular registered check without remembering its folder:

```matlab
nhpulseRunTests('tests', {'nhpulseTestAppExecution'}, ...
    'outputDir', fullfile(pwd, 'test-results', 'application'));
```

Suite membership, prerequisite functions, and explicit test arguments are kept
in `nhpulseTestCatalog.m`. Add new checks there rather than relying on automatic
discovery of every function whose name resembles a test. Existing test functions
can still be called directly for their additional options.

## GitHub Actions

[The CI workflow](../.github/workflows/tests.yml) runs the fast suite on Linux
and Windows with MATLAB R2024a for pull requests, pushes to `main`, and manual
dispatch. Open the repository's **Actions > MATLAB fast tests** page to inspect
job logs and download the test reports. A failed check fails its job; reports
are uploaded even after test failure, when available. CI first runs after this
workflow is pushed to GitHub, not merely when the files are saved locally.

The workflow uses the official
[MathWorks setup action](https://github.com/matlab-actions/setup-matlab) and
[command action](https://github.com/matlab-actions/run-command). Public-project
use of this base-MATLAB workflow does not require a license-token secret under
the actions' documented licensing conditions. Private repositories or workflows
using other licensed products may need additional configuration. No third-party
solvers or participant data are downloaded by this workflow.

CI is a repeatable regression check, not a replacement for the full reviewer
walkthrough. Real ROAST solves, platform-specific native-library setup, manual
GUI interaction, and printed-cap inspection remain separate acceptance tests.
Use [Validation](validation.md) to verify and log a completed workflow run;
`nhpulseRunTests` does not append a machine-validation entry automatically.
