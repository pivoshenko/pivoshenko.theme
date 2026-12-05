# Render a Flavor

Rendering turns one palette in `themes/palettes/` into one file per port under `dist/<tool>/`, plus the Stylus bundle. A maintainer runs it after editing a palette, a template, or a userstyle, and expects the committed `themes/dist/` to match a fresh render exactly.

## Sub-Features

- `render-sweep` renders every `*.jinja` under `themes/templates/` for one flavor
- `render-names` maps template names to output names, including multi-file and fixed-name ports
- `render-drift` shows the committed `themes/dist/` equals a fresh render
- `render-edit` proves a palette or template edit changes exactly the intended files
- `render-strict` fails hard when a template references a slot a palette lacks

## How to Get to It (User POV)

- Run `just render-themes` (all flavors) or `just render-theme-<flavor>` from the repo root
- Run `uv run scripts/render.py --palette themes/palettes/<flavor>.json` directly, optionally with `--templates-dir` and `--output-dir`

## Driving It With verify.sh

Preconditions:

- `$V doctor` exits 0
- A run id from `$V init`

- **Sweep.** Render all flavors. Run `VERIFY_RUN=<id> $V render all`. Each flavor prints `OK: rendered <flavor> ... (34 templates)`, and `evidence/render-<flavor>.log` ends with `Finished rendering theme <flavor>` and `Wrote import bundle`
- **Names.** Check the irregular outputs exist in the scratch dist. Run `ls <root>/<id>/work/dist/telegram <root>/<id>/work/dist/obsidian <root>/<id>/work/dist/zen`. Telegram shows `<flavor>-desktop`, `<flavor>-ios`, `<flavor>-macos` (no extension); obsidian shows `<flavor>.css` and `<flavor>.manifest.json`; zen shows `<flavor>.userChrome.css` and `<flavor>.userContent.css`
- **Drift.** Compare against the committed tree. Run `VERIFY_RUN=<id> $V drift all`. On a clean checkout it prints `OK: no drift`. Any `CHANGED`, `NEW`, or `STALE` line exits 1 and `evidence/drift.txt` holds the diff
- **Edit.** With your palette or template edit in the working tree, run `VERIFY_RUN=<id> $V render all` then `VERIFY_RUN=<id> $V drift all`. The `CHANGED` list is exactly the ports that use the edited slot or template, across all three flavors when the template is shared. Then run `just render-themes` and `git status --short themes/dist`. The modified files equal the `CHANGED` list. Commit `themes/dist/` with the edit
- **Strict.** To confirm a template references only slots every palette defines, render all three flavors. A missing slot fails one flavor with `jinja2.exceptions.UndefinedError: '<slot>' is undefined` in `evidence/render-<flavor>.log`, and `render` prints `FAIL: render <flavor>`
- **Proof.** Cite `evidence/render-<flavor>.log` and `evidence/drift.txt`. For an edit, also cite the `git status --short themes/dist` output

## Gotchas

- Nothing in CI checks `themes/dist/` for drift. A green CI says nothing about stale output; only `drift` does
- `=#{{` is rewritten to `={{` before rendering, so a literal `#` right before an expression disappears. `.hex` already carries its `#`. A drift diff showing `##` or a missing `#` points here
- `{{ if(` is rewritten to `{{ iif(` for the Whiskers dialect. Write `iif` in new templates
- Drift on one flavor only after a shared-template edit usually means a slot is missing from one palette, not a template bug
- A template named anything other than `theme.<ext>.jinja` lands under a different name (see `_render_target_from_template`). Check the scratch dist path before adding the README install section
- `drift` compares against the working tree, not HEAD. Uncommitted files under `themes/dist/` are part of the baseline; `doctor` lists them
- The in-place `just render-themes` rewrites all 105 committed files. If `git status` shows more churn than `drift` reported, someone else's uncommitted edit is in the tree
