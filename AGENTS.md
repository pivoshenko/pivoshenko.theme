# AGENTS.md

Guidance for Claude Code when working in this repository.

`pivoshenko.theme` renders three dark flavors (`morok`, `popil`, `vatra`) from JSON palettes into per-tool
ports, plus [Stylus](https://github.com/openstyles/stylus) userstyles. No runtime library - it is a code generator plus its generated output.
Python + [uv](https://docs.astral.sh/uv) for `scripts/`, [`just`](https://github.com/casey/just) as the task runner. `README.md` covers the flavors and every port.

## Docs

- `CONTRIBUTING.md` - setup, the `just` table, branch, commit and pull request rules
- `docs/deployment/ci_cd.md` - the CI and Deploy workflows, their triggers and jobs

## Landmines

- **`themes/dist/` is committed and nothing in CI checks it for drift.** Regenerate and commit it in the
  same change as any palette or template edit, or stale output ships unnoticed
- **Tests cover only the pure helpers in `scripts/`.** `tests/` imports `render` and `bundle` as top-level
  modules via [pytest](https://github.com/pytest-dev/pytest)'s `pythonpath` and [ty](https://docs.astral.sh/ty)'s `extra-paths`; nothing tests the rendered output, so the render
  is still the gate for palette and template edits
- **`themes/dist/` stays committed.** theme.pivoshenko.dev reads it, so never leave it
  deleted; if it is, run `just build` again
- **`=#{{` is rewritten to `={{` before rendering** (see below), so a literal `#` immediately before an
  expression is silently swallowed
- **A color slot added to one palette must be added to all three.** The [Jinja](https://github.com/pallets/jinja) environment uses
  `StrictUndefined`, so the other two flavors fail the render hard instead of emitting an empty string
- **`themes/userstyles/lib/` is gitignored and has no generator recipe.** The authoritative copies are the
  hosted gists pinned at the top of the `justfile`; the local files exist only for offline Less resolution.
  Palette edits do not propagate to them - update the gists by hand or the userstyles keep the old colors

## Verifying a Change

The tests do not check `themes/dist/`, so the render is the gate. After any palette or template edit run
`just build`, then `git status themes/dist`: the changed files should be exactly the ones you
intended. Unexpected churn means you touched something shared by other ports; no churn at all means your
edit never reached the renderer. Run `just check` before a PR - Python linting runs from the project venv,
so run `just install` first.

To verify without touching `themes/dist/`, use the `verify-pivoshenko-theme` skill in
`.claude/skills/verify-pivoshenko-theme/`: it renders into a scratch dir, reports drift against the committed
tree, and checks the preview, ghostty, bat, and Stylus outputs in the real tools.

## The Render Pipeline

```
themes/palettes/<flavor>.json  ->  scripts/render.py  ->  themes/dist/<tool>/<flavor>.<ext>
                                   (themes/templates/<tool>/*.jinja)
```

`scripts/render.py` loads one palette, builds a Jinja context, and renders **every** `*.jinja` under
`themes/templates/` recursively. One invocation = one flavor = a full sweep of all templates.

Template context (`_build_context`): every palette color as a bare name with a `.hex` attribute
(`{{ mauve.hex }}`); `role.bg.*` / `role.fg.*` / `role.border.*` / `role.accent.*` semantic aliases resolved
from the palette's `roles` block (`{{ role.bg.canvas.hex }}`); `{{ name }}` and `flavor.dark` /
`flavor.light`; the globals `iif(cond=, t=, f=)`, `| mix(color=, amount=)`, `| get(key="hex")`, `| rgb`.

`_normalize_template` rewrites every template first, for compatibility with the Catppuccin Whiskers
dialect the templates were written in: `{{ if(` becomes `{{ iif(`, `=#{{` becomes `={{`. The swallowed `#`
is deliberate - `.hex` carries its own, so ghostty's `palette = 1=#{{ red.hex }}` emits `1=#df7c7b`.

`_render_target_from_template` maps template filename to output path. `templates/<tool>/theme.<ext>.jinja`
-> `dist/<tool>/<flavor>.<ext>` is the normal case; other filenames land differently (multi-file ports like
obsidian and zen, fixed-name artifacts like telegram), so read it before naming a template anything else.
`templates/preview/` is an ordinary port: it renders to `dist/preview/<flavor>.html` and shows up in the
site's port grid like any other.

## Adding a Port

1. Add `themes/templates/<tool>/theme.<ext>.jinja`
2. `just build`
3. Commit the generated `themes/dist/<tool>/{morok,popil,vatra}.<ext>` alongside the template
4. Add an install section to `README.md` under `## Ports`
5. Update the site's port metadata (group, description, README anchor, swatches, icon) so the new port is
   not shown as ungrouped

## Userstyles

`scripts/bundle.py` packs `themes/userstyles/styles/*/style.user.less` into a single Stylus import JSON at
`themes/dist/stylus/<flavor>.json`. Style sources are single-copy: every `style.user.less` `@import`s the
*morok* lib gist, and per-flavor output comes from `--rewrite-import OLD_URL NEW_URL`, which swaps that
import for the popil or vatra gist.

## Palettes

A palette is `name`, `flavor`, a flat `colors` map, and a `roles` map from semantic names to slot names.
The site classifies slots by name, so a new slot name has to fall into the `text` / `surface` prefix rules
or it is treated as an accent.
