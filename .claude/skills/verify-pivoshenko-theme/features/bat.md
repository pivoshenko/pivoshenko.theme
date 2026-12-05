# Bat Port

The bat port is a TextMate theme (`dist/bat/<flavor>.tmTheme`) that a user drops into bat's themes directory, compiles with `bat cache --build`, and selects with `--theme="<flavor>"`.

## Sub-Features

- `bat-build` compiles into bat's theme cache without parse errors
- `bat-list` appears under its flavor name in `bat --list-themes`
- `bat-highlight` colors source code with the flavor's palette

## How to Get to It (User POV)

- Copy `themes/dist/bat/<flavor>.tmTheme` to `~/.config/bat/themes/`, run `bat cache --build`, and set `--theme="<flavor>"` in `~/.config/bat/config`, per the README's Bat section

## Driving It With verify.sh

Preconditions:

- `$V doctor` shows `OK: bat`
- `VERIFY_RUN=<id> $V render <flavor>` succeeded

- **Install.** Run `VERIFY_RUN=<id> $V bat <flavor>`. It copies the theme into `<work>/bat-<flavor>/config/themes/` and runs `bat cache --build` with `BAT_CONFIG_DIR` and `BAT_CACHE_PATH` pointed there, so the user's own bat cache is never touched. A parse failure fails with `bat could not parse <flavor>.tmTheme`
- **List.** The same call requires `<flavor>` as an exact line of `bat --list-themes`
- **Highlight.** It highlights a short Python sample with `--theme=<flavor> --color=always` and `COLORTERM=truecolor`, fails on any stderr warning, and requires at least 3 distinct palette colors as `38;2;r;g;b` escapes. Morok and popil both hit 8
- **Proof.** It prints `OK: bat highlights with <flavor> (<n> palette colors ...)`. Cite `evidence/bat-<flavor>.ansi` (view with `cat` in a truecolor terminal) and `evidence/bat-<flavor>-build.txt`

## Gotchas

- bat exits 0 when `cache --build` fails to parse a theme and when `--theme` names an unknown theme; it only prints to stderr. Never accept a bat exit code as proof
- Without `COLORTERM=truecolor` bat may downsample to 256 colors and the palette match fails
- An unknown theme falls back to the default theme silently in the output, which still contains color escapes. The palette-color count is what rules that out
