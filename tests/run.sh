#!/usr/bin/env bash
# Usage: tests/run.sh <factorio folder> [extra mod folders...]
# Runs the tests in a headless game. Set DLC=1 to load Space Age, when that install has it.
set -euo pipefail
factorio=$(realpath "$1"); shift
root=$(realpath "$(dirname "$0")/..")
work=$(mktemp -d "${TMPDIR:-/tmp}/actest.XXXX"); trap 'rm -rf "$work"' EXIT
mkdir "$work/mods"
ln -s "$root" "$work/mods/advanced-concrete"
ln -s "$root/tests/${TEST_MOD:-aconcrete-tests}" "$work/mods/${TEST_MOD:-aconcrete-tests}"
for mod in "$@"; do ln -s "$(realpath "$mod")" "$work/mods/"; done
dlc=$([ "${DLC:-0}" = 1 ] && echo true || echo false)
cat > "$work/mods/mod-list.json" <<J
{"mods":[{"name":"base","enabled":true},{"name":"space-age","enabled":$dlc},{"name":"quality","enabled":$dlc},{"name":"elevated-rails","enabled":$dlc},{"name":"recycler","enabled":$dlc}]}
J
printf '[path]\nread-data=%s/data\nwrite-data=%s\n' "$factorio" "$work" > "$work/config.ini"
run() { "$factorio/bin/x64/factorio" --config "$work/config.ini" --mod-directory "$work/mods" "$@"; }
run --create "$work/test.zip" > "$work/create.log" 2>&1 || { tail -40 "$work/create.log"; exit 1; }
run --benchmark "$work/test.zip" --benchmark-ticks "${TICKS:-3000}" --benchmark-runs 1 > "$work/run.log" 2>&1 || true
[ -z "${KEEP_LOG:-}" ] || cp "$work/run.log" "$KEEP_LOG"
grep -oE 'ACTEST.*|Performed.*|avg:.*' "$work/run.log" || true
if grep -q 'ACTEST DONE .* 0 failed' "$work/run.log"; then exit 0; fi
grep -iE -A12 'error' "$work/run.log" | head -40 || true
exit 1
