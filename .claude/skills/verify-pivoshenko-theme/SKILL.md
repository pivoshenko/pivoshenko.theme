---
name: verify-pivoshenko-theme
description: Drive the pivoshenko.theme generator (scripts/render.py and scripts/bundle.py) the way a maintainer does and prove its output in real consumers - scratch render of the morok/popil/vatra flavors, drift against the committed themes/dist/, the preview HTML in headless Chrome, the ghostty and bat ports in the real tools, and the Stylus bundle's per-flavor lib import. Use after any palette, template, userstyle, or script change, before claiming a port works, or when themes/dist/ looks stale.
---

# Verify pivoshenko.theme

The product is a code generator, not a running app. Its user surface is the render CLI (`scripts/render.py`, `scripts/bundle.py`, wrapped by `just build`) and the files it writes, which people load into real tools. Verifying means rendering into a scratch directory, comparing against the committed `themes/dist/`, and loading the output into the tools that consume it. Secondary surfaces this skill does not drive: theme.pivoshenko.dev (the site that reads `themes/dist/`) and the ports with no headless validator here (helix, zed, k9s, telegram, and the rest).

All commands run from the repo root through `.claude/skills/verify-pivoshenko-theme/verify.sh` (below as `$V`). Claude Code does not keep shell variables between Bash calls, so prefix each call with `VERIFY_RUN=<id>` or set both in the same call.

## Launch

There is no server. Launch means the venv exists and a run directory is created.

1. `just install` once if `$V doctor` reports the venv missing
2. `V=.claude/skills/verify-pivoshenko-theme/verify.sh; $V init` prints a run id such as `20261205-132916-84285`. It creates `<root>/<id>/work/` and `<root>/<id>/evidence/`, where `<root>` is `${VERIFY_ROOT:-$TMPDIR}/pivoshenko-theme-verify`. macOS purges `$TMPDIR` over time, so set `VERIFY_ROOT` to a lasting directory when the evidence has to outlive the session
3. `VERIFY_RUN=<id> $V render all` (or one flavor) runs the exact per-flavor pipeline from `just build-package` - `render.py --palette themes/palettes/<flavor>.json` plus `bundle.py` with the justfile's `--rewrite-import` gist URLs - but with `--output-dir <work>/dist`, so the committed tree is never written

Ready means each flavor printed `OK: rendered <flavor> ... (34 templates)` (the count tracks `find themes/templates -name '*.jinja' | wc -l`). A failed render prints the log tail and names `evidence/render-<flavor>.log`.

The helper calls `.venv/bin/python` directly instead of `uv run`, because `uv run` syncs `.venv` and the working tree may hold uncommitted `pyproject.toml` / `uv.lock` edits that are not yours to apply.

## Doctor

`$V doctor` is read-only. It reports the repo path and HEAD, the run root, whether the venv imports `jinja2` and `loguru` (FAIL means `just install`), whether the venv matches `uv.lock` (WARN only), that all three palettes and `*_lib_url` justfile pins exist, the template and userstyle counts, any uncommitted changes under `themes/`, and whether ghostty, bat, and Chrome are installed (SKIP if not; only the matching subcommand needs each). Exit 0 means the scratch render will work. Run it first, and again whenever a result looks wrong.

## Isolation

- Scratch runs are fully isolated: each `init` gets its own work dir, and bat runs with its own `BAT_CONFIG_DIR` / `BAT_CACHE_PATH`, Chrome with its own `--user-data-dir`. Any number can run side by side
- The in-place path (`just build`) writes the shared, committed `themes/dist/` and cannot run side by side with another in-place run or with a teammate's uncommitted render. Use it only as the final step of a palette or template edit, never as a verification probe

## Drive

| Command                                   | What it proves                                                                                                                                                                                            |
| ----------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `VERIFY_RUN=<id> $V render <flavor\|all>` | The generator runs end to end for that flavor                                                                                                                                                             |
| `VERIFY_RUN=<id> $V drift <flavor\|all>`  | The committed `themes/dist/` equals a fresh render: reports `CHANGED`, `NEW` (not committed), `STALE` (committed, nothing renders it). Exit 1 on drift                                                    |
| `VERIFY_RUN=<id> $V preview <flavor>`     | `preview/<flavor>.html` loads in headless Chrome, screenshot written, DOM title and palette hexes present                                                                                                 |
| `VERIFY_RUN=<id> $V ghostty <flavor>`     | Ghostty's own parser accepts the theme, and installed by name in a scratch config dir (`themes/<flavor>` plus `theme = <flavor>`) it resolves palette slot 1 / background to the palette's `red` / `base` |
| `VERIFY_RUN=<id> $V bat <flavor>`         | bat builds the theme into an isolated cache, lists it, and highlights a sample with at least 3 palette colors in its 24-bit escapes                                                                       |
| `VERIFY_RUN=<id> $V stylus <flavor>`      | The Stylus bundle parses, bundles every userstyle, and every style imports this flavor's lib gist and no other flavor's                                                                                   |
| `VERIFY_RUN=<id> $V cleanup`              | Removes the work dir and records `git status` after the run                                                                                                                                               |

Each subcommand after `render` reads the scratch render, so run `render` first. Feature recipes live in `features/`; start at `features/README.md`.

## Evidence

Evidence goes to `<root>/<id>/evidence/` and survives cleanup:

- `head.txt`, `git-status-before.txt`, `git-status-after.txt` - what was verified, and `git status` plus hashes of the diff and untracked files as proof the repo was not touched
- `render-<flavor>.log` - the full render and bundle log
- `drift.txt` - every drifted path plus a unified diff
- `preview-<flavor>.png`, `preview-<flavor>.dom.html`, `chrome-<flavor>.log`
- `ghostty-<flavor>.txt` - validator output plus the asserted lines
- `bat-<flavor>-build.txt`, `bat-<flavor>.ansi`, `bat-<flavor>-stderr.txt`
- `stylus-<flavor>.txt` - style count and the asserted import URL

Proof standards:

- Exercise the real path: the same `render.py` / `bundle.py` arguments the justfile uses, and the real consumer tool parsing the output. Do not import `render` and call `_build_context` - that is what `tests/` already does, and it says nothing about the rendered files
- Assert content, not exit codes. bat exits 0 on a theme it failed to parse and on an unknown `--theme`; Chrome writes a screenshot of whatever loads. The helper checks stderr and traced palette values for that reason
- For a palette or template edit, the proof is the drift list: exactly the files you meant to change appear as `CHANGED`, nothing else. Then the in-place render must produce the same list in `git status --short themes/dist`
- Name the flavor and subcommand with every artifact you cite, and report a SKIP (tool not installed) as a skip, never as a pass

## Cleanup

`VERIFY_RUN=<id> $V cleanup` deletes `<root>/<id>/work/` (scratch dist, bat and ghostty config dirs, Chrome profile) and writes `evidence/git-status-after.txt`. It never touches `evidence/` or the repo. Compare `git-status-before.txt` with `git-status-after.txt`: they must match unless you deliberately ran the in-place render. Every process the helper starts (render, bat, headless Chrome) exits on its own, so there is nothing to kill. Delete old runs with `rm -rf <root>/<id>` only when their evidence is no longer needed.

## Helpers

- `verify.sh` - the harness above. Run with no arguments for the usage block. It reads the gist URLs from the `justfile`, so re-pinning a gist needs no edit here
