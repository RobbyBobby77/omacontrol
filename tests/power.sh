#!/bin/bash
# lib/power.sh: the battery reading, from upower reports kept here as text.
# Run: bash tests/power.sh
set -uo pipefail
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$repo/lib/core.sh"; source "$repo/lib/power.sh"
pass=0 fail=0
check() { if eval "$2"; then pass=$((pass + 1)); else echo "FAIL $1"; fail=$((fail + 1)); fi; }

report() {
  cat <<EOF
  native-path:          BAT0
  battery
    present:             yes
    state:               discharging
    warning-level:       none
    energy:              45.798 Wh
    energy-empty:        0 Wh
    energy-full:         66.238 Wh
    energy-full-design:  70.003 Wh
    energy-rate:         12.959 W
    charge-cycles:       $1
    time to empty:       3.5 hours
    percentage:          69%
    capacity:            94.6217%
EOF
}

# A firmware that does not count cycles says N/A; the rest must survive it.
capture() { report "N/A"; }
r=$(power_battery_reading /fake/BAT0)
check "N/A cycles keeps the reading" '[[ $(jq -r .percentage <<<"$r") == 69 ]]'
check "N/A cycles reads as null" '[[ $(jq -r .cycles <<<"$r") == null ]]'
check "health kept" '[[ $(jq -r .health <<<"$r") == 94.6217 ]]'

capture() { report "-1"; }
check "-1 cycles reads as null" '[[ $(power_battery_reading /fake/BAT0 | jq -r .cycles) == null ]]'

capture() { report "312"; }
check "a counted battery says how many" '[[ $(power_battery_reading /fake/BAT0 | jq -r .cycles) == 312 ]]'

echo "passed $pass, failed $fail"
(( fail == 0 ))
