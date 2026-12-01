#!/bin/bash
# lib/store.sh and the Lua it feeds, in a sandbox: never touches the real
# store, and Hyprland is a stub. Run: bash tests/store.sh
set -uo pipefail
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
L=$repo/lib
D=$(mktemp -d)
export OMACONTROL_STORE=$D/store.json OMACONTROL_HYPR_DIR=$D/hypr
source "$L/core.sh"; source "$L/store.sh"
render_managed() { :; }
hyprctl() { :; }
pass=0 fail=0
check() { if eval "$2"; then echo "ok   $1"; pass=$((pass+1)); else echo "FAIL $1"; fail=$((fail+1)); fi; }

# 1. missing store -> {} and write works
rm -f "$STORE"; ( note_store '.a = 1' ); check "fresh write" '[[ $(cat "$STORE") == "{\"a\":1}" ]]'

# 2. trailing junk: not treated as empty or as two docs; quarantined, data kept
printf '{"hyprOriginal":{"blur":true}}\n{bad' >"$STORE"
check "read_store on junk gives one doc" '[[ $(read_store | wc -l) -eq 1 ]]'
( note_store '.newsRead = ["x"]' ) 2>$D/err
check "junk store kept aside" 'ls "$STORE".broken-* >/dev/null 2>&1 && grep -q blur "$STORE".broken-*'
check "warning printed" 'grep -q "not valid JSON" $D/err'
check "new store valid" 'jq -e ".newsRead == [\"x\"]" "$STORE" >/dev/null'
rm -f "$STORE".broken-*

# 3. unreadable store (a directory / FIFO) -> refuse, nothing written
rm -f "$STORE"; mkfifo "$STORE"
( OMACONTROL_READ_TIMEOUT=1; note_store '.a = 2' ) 2>$D/err; rc=$?
check "unreadable store refuses write" '[[ $rc -ne 0 ]] && [[ -p "$STORE" ]]'
rm -f "$STORE"

# 4. filter producing nothing / two values refused
echo '{"keep":1}' >"$STORE"
( note_store 'empty' ) 2>/dev/null; check "empty filter refused" '[[ $(cat "$STORE") == "{\"keep\":1}" ]]'
( note_store '., .' ) 2>/dev/null; check "two-value filter refused" '[[ $(cat "$STORE") == "{\"keep\":1}" ]]'

# 5. concurrency: 40 parallel increments, none lost
echo '{"n":0}' >"$STORE"
for i in $(seq 40); do ( note_store '.n += 1' ) & done; wait
check "40 concurrent writes all kept" '[[ $(jq .n "$STORE") -eq 40 ]]'

# 6. reentrant lock: nested edit inside an edit does not deadlock
render_managed() { note_store '.rendered = true'; }
( timeout 5 bash -c "source $L/core.sh; source $L/store.sh; render_managed() { note_store '.rendered = true'; }; edit_store '.x = 1'" )
check "nested lock no deadlock" 'jq -e ".rendered and .x == 1" "$STORE" >/dev/null'

# 7. Lua control-char stripping in render
source "$L/hypr.sh"; source "$L/options.sh"; source "$L/monitors.sh" 2>/dev/null
store='{"hypr":{"kb-options":"a\u0001b\tc"},"devices":{"dev\u0002x":{"kb_variant":"q\u0003"}}}'
render_extras_lua() { :; }; render_window_rules_lua() { :; }; render_workspace_setups_lua() { :; }
mkdir -p "$HYPR_DIR"; render_managed_lua "$store"
if command -v luac >/dev/null; then check "generated lua compiles" 'luac -p "$HYPR_DIR/omacontrol.lua"'
else check "no raw \\u escapes in lua" '! grep -q "\\\\u00" "$HYPR_DIR/omacontrol.lua"'; fi
check "tab kept as \\t" 'grep -q "ab\\\\tc" "$HYPR_DIR/omacontrol.lua"'

# 8. argv guard
out=$(bash "$repo/bin/omacontrol" set kb-options $'x\x01y' 2>&1); rc=$?
check "control char in argv refused" '[[ $rc -ne 0 && $out == *"control character"* ]]'

rm -rf "$D"
echo "passed $pass, failed $fail"
(( fail == 0 ))
