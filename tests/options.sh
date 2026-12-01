#!/bin/bash
# lib/options.sh: what a typed value becomes in Lua, and what is refused.
# Pure functions only — no Hyprland needed. Run: bash tests/options.sh
set -uo pipefail
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$repo/lib/core.sh"; source "$repo/lib/options.sh"
pass=0 fail=0

ok() {   # kind value spec expected-literal
  local got; got=$(option_literal "$1" "$2" "$3")
  if [[ $? -eq 0 && $got == "$4" ]]; then pass=$((pass + 1)); else echo "FAIL $1 '$2' -> '$got' (wanted '$4')"; fail=$((fail + 1)); fi
}
no() {   # kind value spec
  if option_literal "$1" "$2" "$3" >/dev/null 2>&1; then echo "FAIL $1 '$2' was accepted"; fail=$((fail + 1)); else pass=$((pass + 1)); fi
}

any='{"min":null,"max":null}'
range='{"min":0,"max":20}'
vrr='{"min":0,"max":3,"map":[{"fullscreen_game":3},{"fullscreen":2},{"on":1},{"off":0}]}'

ok bool true "$any" true;              no bool yes "$any"
ok int 7 "$range" 7;                   no int 21 "$range";        no int 1.5 "$range"
ok enum 2 "$vrr" 2;                    ok enum Fullscreen "$vrr" 2; no enum 7 "$vrr"; no enum sometimes "$vrr"
ok float 0.25 "$any" 0.25;             no float abc "$any"
ok color 'RGBA(FF000080)' "$any" '"rgba(ff000080)"'; no color red "$any"
ok gradient 'rgba(ff0000ff) rgba(0000ffff) 45deg' "$any" '{ colors = { "rgba(ff0000ff)", "rgba(0000ffff)" }, angle = 45 }'
ok gradient 'rgba(ff0000ff)' "$any" '"rgba(ff0000ff)"'
no gradient '45deg' "$any"
ok gap 5 "$any" 5
ok gap '1 2' "$any" '{ top = 1, right = 2, bottom = 1, left = 2 }'
no gap '1 2 3 4 5' "$any"
ok vec2 '10 -2.5' "$any" '{ 10, -2.5 }';  no vec2 '1' "$any"
ok string 'a "quoted" \ value' "$any" '"a \"quoted\" \\ value"'
no string $'two\nlines' "$any"

t=$(option_table general:col.active_border X)
[[ $t == '{ general = { col = { active_border = X } } }' ]] && pass=$((pass + 1)) || { echo "FAIL table: $t"; fail=$((fail + 1)); }
option_table 'bad name:x' X >/dev/null && { echo "FAIL table accepted a bad name"; fail=$((fail + 1)); } || pass=$((pass + 1))

echo "passed $pass, failed $fail"
(( fail == 0 ))
