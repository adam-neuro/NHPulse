# Reproducible Illustrated Manual

This is a proposed documentation build, not an implemented capture command.
The existing walkthrough and app guides remain the supported instructions.

## Approach

Use one deterministic synthetic example and a scene catalog. Each scene records
its workflow stage, goal, prerequisites, actions, expected result, relevant
settings, capture target, and cross-reference label. Draw option names/defaults
from the stage-settings schema rather than manually duplicating them. Scientific
explanations and selection goals still need authored, reviewed prose.

A MATLAB driver runs stable service functions and replays saved synthetic
selections. It pauses at named capture points after rendering completes. Export
ordinary axes with exportgraphics; capture app/control scenes with exportapp
or a tested figure-window screenshot method. Axes-only exports omit controls
and therefore cannot document a selection GUI. Interactive steps need explicit
saved synthetic selections and a capture mode that does not wait indefinitely
for user input. Avoid generic click-coordinate macros, which are fragile across
platforms, window sizes, and MATLAB versions.

Generate LaTeX sections and figure references from the catalog, then compile
with a table of contents, hyperlinked cross-references, and optionally an index.
Keep explanatory source and captures separate; a capture failure must not leave
a stale image silently labeled as current. Write a capture manifest containing
software revision, configuration, scene identifier, output path, and timestamp.
Use fixed figure sizes and a consistent MATLAB theme for repeatability. An
HTML version or narrated video script can later reuse the same catalog.

## Incremental Build

1. Prototype three scenes: crop-plane selection, anatomical exclusions, and
   final dual-material preview. Verify both plot and control text are legible.
2. Add synthetic replay/capture hooks only where those scenes require them.
3. Expand the catalog across the validated workflow, including dummy versus
   real lead-field behavior and the purpose of each selection step.
4. Freeze a release candidate, regenerate captures, inspect the compiled PDF,
   and record video only after the walkthrough and GUI pass fresh-clone tests.

Only synthetic inputs belong in automated public captures. Do not sweep local
outputs for images: animal photos, phone scans, and private subject information
must not enter public documentation accidentally. A synthetic demonstration
illustrates the workflow; it does not establish physical fit or model accuracy.
