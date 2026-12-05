# pivoshenko.theme Verification Map

This directory is the maintained source for verifying what a user of pivoshenko.theme gets: the rendered ports for the `morok`, `popil`, and `vatra` flavors and the tools that load them. Read this index before driving anything, then use the matching feature file as the recipe.

## Baseline Preconditions

- Work from the repo root with `V=.claude/skills/verify-pivoshenko-theme/verify.sh`
- `$V doctor` exits 0 and shows the expected HEAD
- A run id from `$V init`, passed as `VERIFY_RUN=<id>` on every later call
- `VERIFY_RUN=<id> $V render all` printed `OK: rendered` for all three flavors
- Never run `just render-themes` or `just clean` as a probe. Both write the committed `themes/dist/`

## Driving Conventions

- Every recipe starts from the baseline unless its preconditions say otherwise
- Commands are literal. Keep flavor names and paths unchanged
- Cover all three flavors when a change touches a palette slot or a shared template. One flavor is enough only when the change is flavor-specific
- Treat a SKIP from a missing tool as unverified, not passed

## Proof and Skip Reporting

- Cite the artifact path under `<root>/<id>/evidence/` for every claim
- A generator claim needs a drift result. A port claim needs the consumer tool's verdict on the rendered file
- Report an unreachable path with the command tried and the missing precondition
- Do not report a port as verified through another port's check

## Feature Entry Contract

Each feature file opens with an H1 title and one paragraph describing the user-visible behavior, then exactly four H2 sections in this order:

1. `Sub-Features` lists short IDs, one line per behavior
2. `How to Get to It (User POV)` lists every user entry point
3. `Driving It With verify.sh` starts with `Preconditions:` and pairs each user action with an exact command and its observable result
4. `Gotchas` lists traps that waste or invalidate a run

## Features

- [Render a flavor](./render.md) covers the full template sweep, filename mapping, drift against `themes/dist/`, and the palette or template edit journey
- [Preview page](./preview.md) covers the per-flavor HTML preview in a real browser
- [Ghostty port](./ghostty.md) covers the ghostty theme accepted by ghostty's own parser
- [Bat port](./bat.md) covers the tmTheme built and used by bat
- [Stylus bundle](./stylus.md) covers the userstyles import JSON and its per-flavor lib gist
