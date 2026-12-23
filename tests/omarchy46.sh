#!/bin/bash
# Omarchy 4.5/4.6 compatibility tests: bar-background migration, 6-section bar
# and dock parsing, agent catalogue fallback, usage provider discovery, and
# search-index group scoping. Runs in a sandbox without touching real configs.
set -uo pipefail
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
L=$repo/lib
D=$(mktemp -d)
export OMACONTROL_STORE=$D/store.json
export OMACONTROL_HYPR_DIR=$D/hypr
export OMARCHY_SHELL_JSON=$D/shell.json
export XDG_STATE_HOME=$D/state

source "$L/core.sh"
source "$L/store.sh"
source "$L/shell_config.sh"
source "$L/hypr.sh"
source "$L/options.sh"
source "$L/monitors.sh"
source "$L/devices.sh"
source "$L/menu.sh"
source "$L/usage.sh"
source "$L/setters.sh"
source "$L/state.sh"

render_managed() { :; }
hyprctl() { :; }
pass=0 fail=0
check() { if eval "$2"; then echo "ok   $1"; pass=$((pass+1)); else echo "FAIL $1"; fail=$((fail+1)); fi; }

# 1. Legacy bar-transparent and bar-center-anchor store migration
printf '{"written":{"bar-transparent":"true","bar-center-anchor":"omarchy.clock"}}' >"$STORE"
check "written_changed maps bar-transparent to bar-background" \
  '[[ $(written_changed) == "[\"bar-background\"]" ]]'
written_migrate_bar_settings
check "bar-transparent true migrates to none and drops center-anchor" \
  'jq -e ".written == {\"bar-background\":\"none\"}" "$STORE" >/dev/null'

printf '{"written":{"bar-transparent":"false"}}' >"$STORE"
written_migrate_bar_settings
check "bar-transparent false migrates to opaque" \
  'jq -e ".written == {\"bar-background\":\"opaque\"}" "$STORE" >/dev/null'

# 2. BAR_STATE_JQ and DOCK_STATE_JQ parsing (6 sections + legacy fallbacks)
printf '{"bar":{"layout":{"left":[{"id":"a"}],"centerBegin":[{"id":"b"}],"center":[{"id":"omarchy.clock"}],"centerEnd":[{"id":"c"}],"right":[{"id":"d"}],"tray":[{"id":"e"}]}},"dock":{"autohide":true,"backdrop":true}}' >"$SHELL_JSON"
bar_out=$(jq -cn --argjson cfg "$(read_shell_json)" "$BAR_STATE_JQ")
check "default bar background reads as none (clear)" \
  'jq -e ".background == \"none\"" <<<"$bar_out" >/dev/null'
check "all 6 bar sections read" \
  'jq -e ".layout.centerBegin == [\"b\"] and .layout.centerEnd == [\"c\"] and .layout.tray == [\"e\"]" <<<"$bar_out" >/dev/null'
dock_out=$(jq -cn --argjson cfg "$(read_shell_json)" --argjson dockPinned '["folio"]' "$DOCK_STATE_JQ")
check "legacy dock autohide/backdrop fallbacks read as hidden/glassy" \
  'jq -e ".visibility == \"hidden\" and .background == \"glassy\" and .pinned == [\"folio\"]" <<<"$dock_out" >/dev/null'

printf '{"bar":{"transparent":false}}' >"$SHELL_JSON"
bar_out=$(jq -cn --argjson cfg "$(read_shell_json)" "$BAR_STATE_JQ")
check "legacy transparent:false reads as opaque" \
  'jq -e ".background == \"opaque\"" <<<"$bar_out" >/dev/null'

# 3. Agent catalogue fallback when setup.default.agent.* is absent from menu
mkdir -p "$D/bin"
cat >"$D/bin/omarchy-default-agent" <<'STUB'
#!/bin/bash
if (($# == 0)); then echo "claude"; exit 0; fi
case "$1" in
local) agent="local"; name="Local model" ;;
claude) agent="claude"; name="Claude Code" ;;
agy) agent="agy"; name="Antigravity" ;;
esac
STUB
chmod +x "$D/bin/omarchy-default-agent"
MENU_DEFAULTS=$D/empty-menu.jsonc
MENU_USER=$D/no-user-menu.jsonc
printf '{}' >"$MENU_DEFAULTS"
MENU_ENTRIES_CACHE=""
PATH="$D/bin:$PATH"
agents_out=$(agents_state)
check "agent fallback parses agents from omarchy-default-agent" \
  'jq -e ".current == \"claude\" and (.items | length) == 3 and (.items[] | select(.id == \"agy\") | .label) == \"Antigravity\"" <<<"$agents_out" >/dev/null'

# 4. Usage multi-provider discovery from cache dir
USAGE_CACHE_DIR=$D/state/omarchy/agents/usage
mkdir -p "$USAGE_CACHE_DIR"
printf '{"name":"Claude","ready":true,"tierLabel":"Pro","limits":[{"title":"Session","percent":0.5,"resetsAt":""}]}' >"$USAGE_CACHE_DIR/claude.json"
printf '{"name":"Gemini","ready":true,"tierLabel":"","limits":[{"title":"Daily","percent":0.2,"resetsAt":""}]}' >"$USAGE_CACHE_DIR/agy.json"
printf '{"name":"Codex","ready":false,"limits":[]}' >"$USAGE_CACHE_DIR/codex.json"
usage_accounts() { echo '{}'; }
u_default=$(usage_state)
check "usage_state defaults to default agent and lists ready providers" \
  'jq -e ".provider == \"claude\" and (.providers | map(.id) | sort) == [\"agy\",\"claude\"]" <<<"$u_default" >/dev/null'
u_agy=$(usage_state agy)
check "usage_state switches to requested provider" \
  'jq -e ".provider == \"agy\" and .name == \"Gemini\" and .limits[0].percent == 20" <<<"$u_agy" >/dev/null'

# 5. Search index: Add spacer is not under Dock, and floating finds Default workspace layout
OMACONTROL_DIR=$repo
idx=$(search_index)
check "Add spacer does not inherit Dock heading in search index" \
  'jq -e ".bar[] | select(.label == \"Add spacer\") | .group == \"\"" <<<"$idx" >/dev/null'
check "floating matches Default workspace layout in search index" \
  'jq -e ".layout[] | select(.label == \"Default workspace layout\") | (.description | ascii_downcase | contains(\"floating\"))" <<<"$idx" >/dev/null'

rm -rf "$D"
echo "passed $pass, failed $fail"
(( fail == 0 ))
