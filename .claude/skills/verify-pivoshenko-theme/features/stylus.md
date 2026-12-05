# Stylus Bundle

`scripts/bundle.py` packs every `themes/userstyles/styles/*/style.user.less` into one Stylus import file per flavor (`dist/stylus/<flavor>.json`). A user imports it in Stylus to theme every supported site at once. Sources are single-copy: each style imports the morok lib gist, and the popil and vatra bundles swap that import for their own gist.

## Sub-Features

- `stylus-bundle` produces valid import JSON with a settings block and one entry per userstyle
- `stylus-import` points every style at this flavor's lib gist and at no other flavor's

## How to Get to It (User POV)

- Run `just render-theme-<flavor>`, which runs `bundle.py` after `render.py`
- In the Stylus popup, open `Manage`, then `Import`, and pick `themes/dist/stylus/<flavor>.json`, per the README's Userstyles section

## Driving It With verify.sh

Preconditions:

- `VERIFY_RUN=<id> $V render <flavor>` succeeded (it runs `bundle.py` with the justfile's arguments)

- **Bundle.** Run `VERIFY_RUN=<id> $V stylus <flavor>`. It parses `<work>/dist/stylus/<flavor>.json`, requires the first entry to hold `settings`, and requires one style per `style.user.less` source (133 at the time of writing)
- **Import.** The same call requires every style's `sourceCode` to contain this flavor's gist URL, read from `<flavor>_lib_url` in the `justfile`, and fails if any other flavor's gist URL appears anywhere in the bundle
- **Proof.** It prints `OK: stylus <flavor>: styles=<n> all import <url>`. Cite `evidence/stylus-<flavor>.txt`

## Gotchas

- `--rewrite-import` is a plain string replace that is silently skipped when the old URL is absent. If a style's import drifts from the pinned morok URL, popil and vatra keep pointing at morok; this check is what catches it
- `themes/userstyles/lib/` is gitignored and not generated. Palette edits never reach the hosted gists, so a passing bundle can still ship old colors until the gists are updated by hand
- Importing writes into a real Stylus profile. Do not drive the browser import against the user's own profile
