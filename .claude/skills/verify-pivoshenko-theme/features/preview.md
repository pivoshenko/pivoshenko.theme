# Preview Page

Each flavor renders a standalone `preview/<flavor>.html` showing its semantic roles, sample UI panels with a syntax sample, and the raw palette. It is an ordinary port and appears in the site's port grid, so a maintainer opens it to eyeball a palette change.

## Sub-Features

- `preview-load` opens the page in a real browser without errors
- `preview-roles` shows every `role.*` swatch with its hex
- `preview-palette` shows every raw palette slot with its hex

## How to Get to It (User POV)

- Open `themes/dist/preview/<flavor>.html` in a browser after a render
- Browse the preview entry in theme.pivoshenko.dev's port grid (outside this repo, not driven here)

## Driving It With verify.sh

Preconditions:

- `$V doctor` shows `OK: chrome`
- `VERIFY_RUN=<id> $V render <flavor>` succeeded

- **Load and capture.** Run `VERIFY_RUN=<id> $V preview <flavor>`. It prints `OK: preview <flavor>` after headless Chrome writes `evidence/preview-<flavor>.png` (1280x1500) and `evidence/preview-<flavor>.dom.html`
- **Identity.** The DOM title is `<flavor> - preview`; the helper fails otherwise
- **Palette carried.** The DOM contains the palette's `base`, `text`, `blue`, `red`, `green`, and `mauve` hexes; the helper names any missing slot
- **Look.** Read `evidence/preview-<flavor>.png`. Expect the flavor name as the heading, then `ROLES`, `UI PANELS` (Surface, Raised, Sunken with a highlighted code sample), and `RAW PALETTE` with 26 swatches
- **Proof.** Cite the PNG and the DOM file. For a palette edit, capture before and after in two runs and compare the swatches you changed

## Gotchas

- Each Chrome call is capped at `VERIFY_CHROME_TIMEOUT` seconds (default 60). On a Linux host with no display, GPU, or dbus, `--screenshot` can hang until killed while `--dump-dom` still works; the helper then warns `chrome screenshot exited 124`, fails with `no screenshot written`, and the PNG is unverified. Report that as a skip of the Look check, not a pass. Before retrying, check for a leftover headless `chrome` process from the hung call and kill it
- Chrome prints `Trying to load the allocator multiple times` to stderr on macOS. It is noise and lands in `evidence/chrome-<flavor>.log`
- The screenshot proves only that something rendered. The DOM hex check is what ties it to the palette
- Long hex labels in the role cards are clipped at 1280px wide; that is the page layout, not a render bug
- The preview reads the scratch render, so it reflects the working tree, not the committed `themes/dist/`
