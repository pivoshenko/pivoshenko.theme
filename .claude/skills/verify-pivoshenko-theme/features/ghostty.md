# Ghostty Port

The ghostty port is a theme file (`dist/ghostty/<flavor>.conf`) that a user copies into ghostty's themes directory and selects with `theme = <flavor>`. It sets the 16 ANSI palette slots, background, foreground, selection, and split divider colors.

## Sub-Features

- `ghostty-parse` is accepted by ghostty's own config parser with no unknown keys or bad values
- `ghostty-install` resolves `theme = <flavor>` from a themes directory, as the README installs it
- `ghostty-palette` maps palette slot 1 to the flavor's `red` and background to its `base`

## How to Get to It (User POV)

- Copy `themes/dist/ghostty/<flavor>.conf` to `~/.config/ghostty/themes/<flavor>` and set `theme = <flavor>` in the ghostty config, per the README's Ghostty section

## Driving It With verify.sh

Preconditions:

- `$V doctor` shows `OK: ghostty`
- `VERIFY_RUN=<id> $V render <flavor>` succeeded

- **Parse.** Run `VERIFY_RUN=<id> $V ghostty <flavor>`. It runs `ghostty +validate-config --config-file=<work>/dist/ghostty/<flavor>.conf`; an unknown key or bad value prints `<file>:<line>:<key>: ...` and fails
- **Install by name.** The same call copies the theme to `<work>/ghostty-<flavor>/xdg/ghostty/themes/<flavor>`, writes `theme = <flavor>` as the config, and runs `ghostty +show-config` with `XDG_CONFIG_HOME` and `HOME` pointed at that scratch dir
- **Palette.** It requires `palette = 1=<red>` and `background = <base>` in the resolved config, using the palette's own values, e.g. `palette = 1=#df7c7b` for morok and `#ec7470` for popil
- **Proof.** It prints `OK: ghostty accepts <flavor>.conf and resolves 'theme = <flavor>' to palette 1 = <hex>`. Cite `evidence/ghostty-<flavor>.txt`, which holds the validator verdict and the resolved lines

## Gotchas

- An unknown theme name is not an error for `+show-config`: it exits 0 and leaves `background` and `palette` out. The resolved-line check is what catches a wrong name or path
- Without the `HOME` override ghostty on macOS can also read `~/Library/Application Support/com.mitchellh.ghostty/config`, mixing the user's settings into the result
- `palette = 1=#{{ red.hex }}` in the template depends on the `=#{{` rewrite. If the output shows `1=##df7c7b` or `1=df7c7b`, the normalizer changed, not the palette
- `+validate-config` and `+show-config` open no window, so they are safe alongside the user's own ghostty
