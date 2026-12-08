#!/usr/bin/env bash
# Render art_src/<frame>/<layer>.svg to frames/<frame>/art/<frame>_<layer>.png with headless Chrome.
# Usage: tools/art/render.sh <frame_id> [layer...]
# Env: ART_SRC (default <repo>/art_src), ART_OUT (default <repo>/frames), CHROME,
#      ART_DEFS (default <repo>/art_src/common/defs.svg).
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ART_SRC="${ART_SRC:-$root/art_src}"
ART_OUT="${ART_OUT:-$root/frames}"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
DEFS="${ART_DEFS:-$root/art_src/common/defs.svg}"

if [[ $# -lt 1 ]]; then echo "usage: render.sh <frame_id> [layer...]" >&2; exit 64; fi
if [[ ! -x "$CHROME" ]]; then echo "render.sh: Chrome not found at $CHROME" >&2; exit 2; fi
frame="$1"; shift
src="$ART_SRC/$frame"
[[ -d "$src" ]] || { echo "render.sh: no such source dir $src" >&2; exit 1; }

layers=("$@")
if [[ ${#layers[@]} -eq 0 ]]; then
    for f in "$src"/*.svg; do
        [[ -e "$f" ]] || continue
        b="$(basename "$f")"; layers+=("${b%.svg}")
    done
fi

[[ ${#layers[@]} -gt 0 ]] || { echo "render.sh: no layer SVGs found in $src" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# inner content of <defs> in defs.svg
sed -e '1,/<defs>/d' -e '/<\/defs>/,$d' "$DEFS" > "$tmp/defs.inner"

outdir="$ART_OUT/$frame/art"
mkdir -p "$outdir"

for layer in "${layers[@]}"; do
    svg="$src/$layer.svg"
    [[ -f "$svg" ]] || { echo "render.sh: missing $svg" >&2; exit 1; }
    head_tag="$(tr '\n' ' ' < "$svg" | grep -o '<svg[^>]*>' | head -1)"
    w="$(printf '%s' "$head_tag" | sed -nE 's/.*[[:space:]]width="([0-9]+)".*/\1/p')"
    h="$(printf '%s' "$head_tag" | sed -nE 's/.*[[:space:]]height="([0-9]+)".*/\1/p')"
    [[ -n "$w" && -n "$h" ]] || { echo "render.sh: $svg needs integer width/height on <svg>" >&2; exit 1; }
    grep -q '<!-- @defs -->' "$svg" || echo "render.sh: warning: no @defs marker in $svg" >&2
    page="$tmp/$layer.html"
    {
        printf '<!DOCTYPE html><html><head><meta charset="utf-8"></head><body style="margin:0;background:transparent;overflow:hidden">\n'
        awk -v df="$tmp/defs.inner" '
            /<!-- @defs -->/ { while ((getline l < df) > 0) print l; close(df); next }
            { print }' "$svg"
        printf '\n</body></html>\n'
    } > "$page"
    out="$outdir/${frame}_${layer}.png"
    rm -f "$out"
    "$CHROME" --headless=new --user-data-dir="$tmp/profile" --no-first-run --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
        --default-background-color=00000000 --window-size="$w,$h" \
        --screenshot="$out" "file://$page" >/dev/null 2>"$tmp/chrome.log" \
        || { echo "render.sh: Chrome failed for $svg" >&2; cat "$tmp/chrome.log" >&2; exit 1; }
    [[ -s "$out" ]] || { echo "render.sh: no output for $svg" >&2; cat "$tmp/chrome.log" >&2; exit 1; }
    echo "wrote $out (${w}x${h})"
done
