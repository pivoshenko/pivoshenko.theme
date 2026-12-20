#!/usr/bin/env bash
# Verification harness for pivoshenko.theme. Every subcommand renders or reads from a scratch run
# directory and never writes into the committed themes/dist/ tree
#
#   verify.sh doctor
#   verify.sh init                       -> prints a run id
#   VERIFY_RUN=<id> verify.sh render <morok|popil|vatra|all>
#   VERIFY_RUN=<id> verify.sh drift <flavor|all>
#   VERIFY_RUN=<id> verify.sh preview <flavor>
#   VERIFY_RUN=<id> verify.sh ghostty <flavor>
#   VERIFY_RUN=<id> verify.sh bat <flavor>
#   VERIFY_RUN=<id> verify.sh stylus <flavor>
#   VERIFY_RUN=<id> verify.sh cleanup    -> removes work/, keeps evidence/

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
ROOT="${VERIFY_ROOT:-${TMPDIR:-/tmp}}"
ROOT="${ROOT%/}/pivoshenko-theme-verify"
FLAVORS="morok popil vatra"

# Kept in step with the justfile by reading it, so a re-pinned gist never needs an edit here
lib_url() {
    sed -n "s/^$1_lib_url := \"\(.*\)\"$/\1/p" "$REPO/justfile"
}

die() { echo "FAIL: $*" >&2; exit 1; }
ok() { echo "OK: $*"; }

need_run() {
    [ -n "${VERIFY_RUN:-}" ] || die "set VERIFY_RUN to the id printed by 'verify.sh init'"
    WORK="$ROOT/$VERIFY_RUN/work"
    EVID="$ROOT/$VERIFY_RUN/evidence"
    [ -d "$WORK" ] || die "no work dir at $WORK (run init, or the run was cleaned up)"
    mkdir -p "$EVID"
}

check_flavor() {
    case " $FLAVORS " in *" $1 "*) ;; *) die "unknown flavor '$1' (expected: $FLAVORS)" ;; esac
}

expand_flavors() {
    if [ "$1" = all ]; then echo "$FLAVORS"; else check_flavor "$1"; echo "$1"; fi
}

py() { "$REPO/.venv/bin/python" "$@"; }

ghostty_bin() {
    command -v ghostty 2>/dev/null && return 0
    [ -x /Applications/Ghostty.app/Contents/MacOS/ghostty ] && echo /Applications/Ghostty.app/Contents/MacOS/ghostty
    return 0
}

chrome_bin() {
    local c
    for c in "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" google-chrome chromium chromium-browser; do
        if [ -x "$c" ]; then echo "$c"; return; fi
        if command -v "$c" >/dev/null 2>&1; then command -v "$c"; return; fi
    done
    return 0
}

# Prints one "r;g;b" per palette color, the form a 24-bit ANSI escape carries
palette_rgbs() {
    py - "$REPO/themes/palettes/$1.json" <<'EOF'
import json, sys
for value in json.load(open(sys.argv[1]))["colors"].values():
    value = value.lstrip("#")
    print(";".join(str(int(value[i:i + 2], 16)) for i in (0, 2, 4)))
EOF
}

palette_hex() {
    py -c 'import json,sys; print(json.load(open(sys.argv[1]))["colors"][sys.argv[2]])' \
        "$REPO/themes/palettes/$1.json" "$2"
}

# The diff hash catches a further edit to a file that was already modified before the run
snapshot() {
    git -C "$REPO" status --short
    echo "diff-sha: $(git -C "$REPO" diff HEAD | shasum | cut -d' ' -f1)"
    echo "untracked-sha: $(git -C "$REPO" ls-files --others --exclude-standard -z | xargs -0 shasum 2>/dev/null | shasum | cut -d' ' -f1)"
}

cmd_doctor() {
    local fail=0
    echo "repo: $REPO"
    echo "head: $(git -C "$REPO" rev-parse --short HEAD) ($(git -C "$REPO" branch --show-current))"
    echo "run root: $ROOT"
    if [ -x "$REPO/.venv/bin/python" ] && py -c "import jinja2, loguru" 2>/dev/null; then
        ok "venv can import jinja2 and loguru"
    else
        echo "FAIL: .venv missing or lacks jinja2/loguru - run 'just install'"; fail=1
    fi
    if (cd "$REPO" && uv sync --check --all-groups --all-extras >/dev/null 2>&1); then
        ok "venv matches uv.lock"
    else
        echo "WARN: venv differs from uv.lock (render still works if the line above is OK)"
    fi
    local f
    for f in $FLAVORS; do
        [ -f "$REPO/themes/palettes/$f.json" ] || { echo "FAIL: missing palette $f"; fail=1; }
        [ -n "$(lib_url "$f")" ] || { echo "FAIL: justfile has no ${f}_lib_url"; fail=1; }
    done
    echo "templates: $(find "$REPO/themes/templates" -name '*.jinja' | wc -l | tr -d ' ')"
    echo "userstyles: $(find "$REPO/themes/userstyles/styles" -name style.user.less | wc -l | tr -d ' ')"
    local dist_dirty
    dist_dirty="$(git -C "$REPO" status --short -- themes/dist themes/palettes themes/templates)"
    if [ -n "$dist_dirty" ]; then
        echo "NOTE: uncommitted changes under themes/ (drift is measured against the working tree):"
        echo "$dist_dirty"
    fi
    [ -n "$(ghostty_bin)" ] && ok "ghostty: $(ghostty_bin)" || echo "SKIP: ghostty not installed"
    command -v bat >/dev/null && ok "bat: $(bat --version)" || echo "SKIP: bat not installed"
    [ -n "$(chrome_bin)" ] && ok "chrome: $(chrome_bin)" || echo "SKIP: chrome/chromium not installed"
    return $fail
}

cmd_init() {
    local id
    id="$(date +%Y%m%d-%H%M%S)-$$"
    mkdir -p "$ROOT/$id/work" "$ROOT/$id/evidence"
    git -C "$REPO" rev-parse HEAD > "$ROOT/$id/evidence/head.txt"
    snapshot > "$ROOT/$id/evidence/git-status-before.txt"
    echo "$id"
}

cmd_render() {
    need_run
    local f
    for f in $(expand_flavors "${1:?flavor}"); do
        local args=()
        [ "$f" != morok ] && args=(--rewrite-import "$(lib_url morok)" "$(lib_url "$f")")
        # Leftovers from an earlier render in this run would hide a removed template from drift
        [ -d "$WORK/dist" ] && find "$WORK/dist" -type f \( -name "$f.*" -o -name "$f-*" \) -delete
        # Chained with && because set -e does not apply inside a subshell on the left of ||
        (
            cd "$REPO" &&
            py scripts/render.py --palette "themes/palettes/$f.json" --output-dir "$WORK/dist" &&
            py scripts/bundle.py --styles-dir themes/userstyles/styles \
                --output "$WORK/dist/stylus/$f.json" ${args[@]+"${args[@]}"}
        ) > "$EVID/render-$f.log" 2>&1 || { tail -20 "$EVID/render-$f.log"; die "render $f (log: $EVID/render-$f.log)"; }
        ok "rendered $f into $WORK/dist ($(grep -c 'Wrote rendered file' "$EVID/render-$f.log") templates)"
    done
}

# A flavor's files are the ones named <flavor>.* or <flavor>-* in each tool dir
cmd_drift() {
    need_run
    [ -d "$WORK/dist" ] || die "nothing rendered yet - run 'verify.sh render' first"
    local report="$EVID/drift.txt" drift=0 f rel
    : > "$report"
    for f in $(expand_flavors "${1:?flavor}"); do
        while IFS= read -r rel; do
            if [ ! -f "$REPO/themes/dist/$rel" ]; then
                echo "NEW (not committed): themes/dist/$rel" >> "$report"; drift=1
            elif ! cmp -s "$WORK/dist/$rel" "$REPO/themes/dist/$rel"; then
                echo "CHANGED: themes/dist/$rel" >> "$report"
                diff -u "$REPO/themes/dist/$rel" "$WORK/dist/$rel" >> "$report" || true
                drift=1
            fi
        done < <(cd "$WORK/dist" && find . -type f \( -name "$f.*" -o -name "$f-*" \) | sed 's|^\./||' | sort)
        while IFS= read -r rel; do
            [ -f "$WORK/dist/$rel" ] || { echo "STALE (committed, no template renders it): themes/dist/$rel" >> "$report"; drift=1; }
        done < <(cd "$REPO/themes/dist" && find . -type f \( -name "$f.*" -o -name "$f-*" \) | sed 's|^\./||' | sort)
    done
    if [ $drift -eq 0 ]; then ok "no drift between scratch render and themes/dist ($1)"; else
        grep -E '^(NEW|CHANGED|STALE)' "$report"; echo "DRIFT: full diff in $report"; return 1; fi
}

cmd_preview() {
    need_run
    local f="${1:?flavor}"; check_flavor "$f"
    local html="$WORK/dist/preview/$f.html" chrome
    [ -f "$html" ] || die "no $html - run 'verify.sh render $f' first"
    chrome="$(chrome_bin)"; [ -n "$chrome" ] || die "chrome/chromium not installed"
    local flags=(--headless=new --disable-gpu --no-first-run --no-default-browser-check
        --disable-extensions "--user-data-dir=$WORK/chrome-profile" --window-size=1280,1500)
    # Bound each Chrome call: on hosts without a working display/GPU stack the screenshot call can
    # hang forever. timeout kills it (exit 124) and the checks below report the failure
    local tmo=(); command -v timeout >/dev/null 2>&1 && tmo=(timeout "${VERIFY_CHROME_TIMEOUT:-60}")
    "${tmo[@]}" "$chrome" "${flags[@]}" "--screenshot=$EVID/preview-$f.png" "file://$html" > "$EVID/chrome-$f.log" 2>&1 \
        || echo "WARN: chrome screenshot exited $? (124 = timed out)" | tee -a "$EVID/chrome-$f.log"
    "${tmo[@]}" "$chrome" "${flags[@]}" --dump-dom "file://$html" > "$EVID/preview-$f.dom.html" 2>> "$EVID/chrome-$f.log" || true
    [ -s "$EVID/preview-$f.png" ] || die "no screenshot written (log: $EVID/chrome-$f.log)"
    grep -q "<title>$f - preview</title>" "$EVID/preview-$f.dom.html" || die "DOM title is not '$f - preview'"
    local name hex missing=0
    for name in base text blue red green mauve; do
        hex="$(palette_hex "$f" "$name")"
        grep -qi "$hex" "$EVID/preview-$f.dom.html" || { echo "missing $name $hex in DOM"; missing=1; }
    done
    [ $missing -eq 0 ] || die "preview DOM does not carry the $f palette"
    ok "preview $f: $EVID/preview-$f.png, DOM carries palette hexes"
}

cmd_ghostty() {
    need_run
    local f="${1:?flavor}"; check_flavor "$f"
    local conf="$WORK/dist/ghostty/$f.conf" g
    [ -f "$conf" ] || die "no $conf - run 'verify.sh render $f' first"
    g="$(ghostty_bin)"; [ -n "$g" ] || die "ghostty not installed"
    "$g" +validate-config "--config-file=$conf" > "$EVID/ghostty-$f.txt" 2>&1 \
        || { cat "$EVID/ghostty-$f.txt"; die "ghostty rejected $conf"; }
    echo "validate-config: exit 0" >> "$EVID/ghostty-$f.txt"
    # Install the way the README says - themes/<flavor> plus 'theme = <flavor>' - in a scratch
    # XDG_CONFIG_HOME and HOME so neither the user's config nor their themes are read
    local home="$WORK/ghostty-$f"
    mkdir -p "$home/xdg/ghostty/themes"
    cp "$conf" "$home/xdg/ghostty/themes/$f"
    echo "theme = $f" > "$home/xdg/ghostty/config"
    XDG_CONFIG_HOME="$home/xdg" HOME="$home" "$g" +show-config > "$home/show-config.txt" 2>&1 \
        || { cat "$home/show-config.txt"; die "ghostty +show-config failed"; }
    # An unresolved theme name leaves these keys out of +show-config entirely
    local red base; red="$(palette_hex "$f" red)"; base="$(palette_hex "$f" base)"
    grep -q "^palette = 1=$red$" "$home/show-config.txt" || die "ghostty did not resolve theme $f to palette 1 = $red"
    grep -q "^background = $base$" "$home/show-config.txt" || die "ghostty did not resolve theme $f to background $base"
    { echo "show-config with theme = $f:"; grep -E '^(background|foreground|palette = 1=)' "$home/show-config.txt"; } >> "$EVID/ghostty-$f.txt"
    ok "ghostty accepts $f.conf and resolves 'theme = $f' to palette 1 = $red"
}

cmd_bat() {
    need_run
    local f="${1:?flavor}"; check_flavor "$f"
    local theme="$WORK/dist/bat/$f.tmTheme"
    [ -f "$theme" ] || die "no $theme - run 'verify.sh render $f' first"
    command -v bat >/dev/null || die "bat not installed"
    local home="$WORK/bat-$f"
    mkdir -p "$home/config/themes"
    cp "$theme" "$home/config/themes/"
    export BAT_CONFIG_DIR="$home/config" BAT_CACHE_PATH="$home/cache" COLORTERM=truecolor
    # bat exits 0 on a theme it failed to parse and on an unknown --theme, so stderr is the signal
    bat cache --build > "$EVID/bat-$f-build.txt" 2>&1
    grep -q "Failed to load" "$EVID/bat-$f-build.txt" && die "bat could not parse $f.tmTheme"
    bat --list-themes --color=never | grep -qx "$f" || die "bat does not list theme $f"
    printf 'def render(palette: str) -> None:\n    count = 14  # sample\n    return "done"\n' > "$home/sample.py"
    bat --theme="$f" --color=always --style=plain --paging=never "$home/sample.py" \
        > "$EVID/bat-$f.ansi" 2> "$EVID/bat-$f-stderr.txt"
    [ -s "$EVID/bat-$f-stderr.txt" ] && { cat "$EVID/bat-$f-stderr.txt"; die "bat warned while highlighting"; }
    local hits=0 rgb
    for rgb in $(palette_rgbs "$f" | sort -u); do
        grep -q "38;2;$rgb" "$EVID/bat-$f.ansi" && hits=$((hits + 1))
    done
    [ $hits -ge 3 ] || die "bat output uses only $hits $f palette colors"
    ok "bat highlights with $f ($hits palette colors in $EVID/bat-$f.ansi)"
}

cmd_stylus() {
    need_run
    local f="${1:?flavor}"; check_flavor "$f"
    local json="$WORK/dist/stylus/$f.json" other
    [ -f "$json" ] || die "no $json - run 'verify.sh render $f' first"
    local styles; styles="$(find "$REPO/themes/userstyles/styles" -name style.user.less | wc -l | tr -d ' ')"
    py - "$json" "$styles" "$(lib_url "$f")" > "$EVID/stylus-$f.txt" <<'EOF' || { cat "$EVID/stylus-$f.txt"; die "stylus bundle $f"; }
import json, sys
data = json.load(open(sys.argv[1]))
expected, url = int(sys.argv[2]), sys.argv[3]
assert "settings" in data[0], "first entry is not the settings block"
styles = data[1:]
assert len(styles) == expected, f"{len(styles)} styles bundled, {expected} sources"
missing = [s["name"] for s in styles if url not in s["sourceCode"]]
assert not missing, f"{len(missing)} styles do not import {url}: {missing[:5]}"
print(f"styles={len(styles)} all import {url}")
EOF
    for other in $FLAVORS; do
        [ "$other" = "$f" ] && continue
        grep -qF "$(lib_url "$other")" "$json" && die "$f bundle still references the $other lib gist"
    done
    ok "stylus $f: $(cat "$EVID/stylus-$f.txt")"
}

cmd_cleanup() {
    need_run
    rm -rf "$WORK"
    snapshot > "$EVID/git-status-after.txt"
    ok "removed $WORK; evidence kept at $EVID"
}

case "${1:-}" in
    doctor) cmd_doctor ;;
    init) cmd_init ;;
    render|drift|preview|ghostty|bat|stylus|cleanup) c="$1"; shift; "cmd_$c" "$@" ;;
    *) sed -n '2,13p' "$0"; exit 2 ;;
esac
