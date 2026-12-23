# Part of OmaControl. Sourced by bin/omacontrol; not run on its own.
#
# What the coding agents on this machine have been spending.
#
# None of it is computed here. `omarchy-agent-usage-<provider>` already
# collects the whole picture — local transcript stats, the provider's own
# authoritative rate limits, balances, spend, and per-model token splits — and
# `omarchy-agent-usage-update` writes each record under
# `~/.local/state/omarchy/agents/usage/`. Omarchy's agents panel reads those
# records directly; so does this page. Recomputing any of it here would be a
# second answer to a question that already has one.

USAGE_CACHE_DIR="${XDG_STATE_HOME:-$HOME_DIR/.local/state}/omarchy/agents/usage"

# Discover every collector installed on this machine rather than keeping a
# hardcoded list that goes stale as Omarchy adds agents.
usage_collectors() {
  local dir="${OMARCHY_PATH:-/usr/share/omarchy}/bin" file name
  {
    for file in "$dir"/omarchy-agent-usage-* /usr/bin/omarchy-agent-usage-*; do
      [[ -x $file ]] || continue
      name=${file##*/omarchy-agent-usage-}
      [[ $name == "update" || -z $name ]] && continue
      printf '%s\n' "$name"
    done
    if [[ -d $USAGE_CACHE_DIR ]]; then
      for file in "$USAGE_CACHE_DIR"/*.json; do
        [[ -r $file ]] || continue
        name=$(basename "$file" .json)
        [[ -n $name ]] && printf '%s\n' "$name"
      done
    fi
  } | sort -u
}

# Map a default-agent id to its collector name when the two differ.
usage_provider_for_agent() {
  case ${1:-} in
    *claude*) printf 'claude' ;;
    *codex*) printf 'codex' ;;
    *fireworks*) printf 'fireworks' ;;
    cursor-agent|cursor) printf 'cursor' ;;
    dsh|deepseek*) printf 'deepseek' ;;
    mcode|minimax*) printf 'minimax' ;;
    ori|openrouter) printf 'openrouter' ;;
    agy|antigravity*|gemini*) printf 'agy' ;;
    *) printf '%s' "${1:-}" ;;
  esac
}

# Map a collector id back to the `omarchy-default-agent` id for launching or
# starring as default. Empty when the collector has no direct CLI harness.
usage_agent_for_provider() {
  case ${1:-} in
    agy) printf 'agy' ;;
    claude) printf 'claude' ;;
    codex) printf 'codex' ;;
    copilot) printf 'copilot' ;;
    cursor) printf 'cursor-agent' ;;
    deepseek) printf 'dsh' ;;
    devin) printf 'devin' ;;
    grok) printf 'grok' ;;
    hermes) printf 'hermes' ;;
    kimi) printf 'kimi' ;;
    local) printf 'local' ;;
    minimax) printf 'mcode' ;;
    muse) printf 'muse' ;;
    opencode) printf 'opencode' ;;
    openrouter) printf 'ori' ;;
    qwen) printf 'qwen' ;;
    *) printf '' ;;
  esac
}

# Every ready cached provider, summarised for the at-a-glance comparison table
# and provider picker. Read straight from Omarchy's cache directory in one pass.
usage_ready_providers() {
  local default_provider=${1:-} file id
  [[ -d $USAGE_CACHE_DIR ]] || { echo '[]'; return; }
  for file in "$USAGE_CACHE_DIR"/*.json; do
    [[ -r $file ]] || continue
    id=$(basename "$file" .json)
    jq -c --arg id "$id" --arg def "$default_provider" '
      select(.ready == true)
      | ([ .limits[]? | {
            label: (.title // .label // ""),
            percent: ((.percent // 0) * 100 | round),
            resetsAt: (.resetsAt // "")
          } ]) as $lims
      | {
          id: $id,
          name: (.name // $id),
          tier: (.tierLabel // ""),
          isDefault: ($id == $def),
          stale: (.limitsStale == true),
          statusText: (.usageStatusText // ""),
          todayTokens: (.todayTotalTokens // 0),
          todayPrompts: (.todayPrompts // 0),
          todaySessions: (.todaySessions // 0),
          sessionLimit: ($lims[0] // null),
          weeklyLimit: ($lims[1] // null),
          topPercent: (([ $lims[].percent ] | max) // null)
        }' "$file" 2>/dev/null
  done | jq -cs 'sort_by((if .isDefault then 0 else 1 end), (.name | ascii_downcase))'
}

# The provider this machine actually sends agent work to, which
# `omarchy-default-agent` tracks.
usage_provider() {
  local current mapped ready_first
  current=$(capture omarchy-default-agent | head -n1)
  mapped=$(usage_provider_for_agent "$current")
  if [[ -n $mapped ]] && { [[ -r "$USAGE_CACHE_DIR/$mapped.json" ]] || command -v "omarchy-agent-usage-$mapped" >/dev/null 2>&1; }; then
    printf '%s' "$mapped"
    return
  fi
  ready_first=$(usage_ready_providers "$mapped" | jq -r '.[0].id // empty')
  if [[ -n $ready_first ]]; then
    printf '%s' "$ready_first"
    return
  fi
  usage_collectors | head -n1
}

# The record, preferring Omarchy's cached file (the same file the bar's agents
# panel reads) and falling back to running the collector directly when uncached.
usage_record() {
  local provider=${1:-} cache
  [[ -n $provider ]] || { echo '{}'; return; }
  cache="$USAGE_CACHE_DIR/$provider.json"
  if [[ -r $cache ]]; then
    local cached
    cached=$(emit_json "$(read_file "$cache")" '')
    [[ -n $cached ]] && { printf '%s\n' "$cached"; return; }
  fi
  command -v "omarchy-agent-usage-$provider" >/dev/null 2>&1 || { echo '{}'; return; }
  # A longer bound than the other readers: this one can be reading a year of
  # transcripts on a first run.
  emit_json "$(timeout 30 "omarchy-agent-usage-$provider" 2>/dev/null \
    | head -c "$OMACONTROL_READ_MAX")" '{}'
}

usage_accounts() {
  local provider=${1:-}
  case $provider in
    claude|codex|grok) ;;
    *) echo '{}'; return ;;
  esac
  command -v omarchy-agent-account-list >/dev/null 2>&1 || { echo '{}'; return; }
  emit_json "$(capture omarchy-agent-account-list "$provider" --json \
    | jq -c 'if type == "array" then (.[0] // {}) else . end
      | { active: (.active // ""),
          threshold: (.threshold // 95),
          accounts: [ .accounts[]? | {
            id: (.id // ""),
            label: (.label // .id // ""),
            email: (.email // ""),
            plan: (.plan // ""),
            active: (.active == true),
            signedIn: (.signedIn == true),
            topPercent: (([ .limits[]? | ((.percent // 0) * 100 | round) ] | max) // null)
          } ] }' 2>/dev/null)" '{}'
}

# Convert an ISO-8601 timestamp or millisecond epoch into Unix seconds so the
# window can render relative/local times with its standard `formatWhen`.
usage_epoch_seconds() {
  local iso=${1:-} ms=${2:-0}
  if [[ $ms =~ ^[0-9]+$ ]] && (( ms > 1000000000000 )); then
    printf '%s' $(( ms / 1000 ))
    return
  fi
  if [[ -n $iso ]]; then
    date -d "$iso" +%s 2>/dev/null && return
  fi
  printf '0'
}

usage_state() {
  local requested=${1:-} default_agent default_provider provider record available providers acct
  local agent_id updated_iso fetched_ms updated_epoch
  default_agent=$(capture omarchy-default-agent | head -n1)
  default_provider=$(usage_provider_for_agent "$default_agent")

  if [[ -n $requested ]] && { [[ -r "$USAGE_CACHE_DIR/$requested.json" ]] || command -v "omarchy-agent-usage-$requested" >/dev/null 2>&1; }; then
    provider=$requested
  else
    provider=$(usage_provider)
  fi

  record=$(usage_record "$provider")
  providers=$(usage_ready_providers "$default_provider")
  available=$(usage_collectors | jq -Rc -s '[ split("\n")[] | select(length > 0) ]')
  acct=$(usage_accounts "$provider")
  agent_id=$(usage_agent_for_provider "$provider")

  updated_iso=$(jq -r '.updatedAt // ""' <<<"${record:-{\}}")
  fetched_ms=$(jq -r '.limitsFetchedAt // 0' <<<"${record:-{\}}")
  updated_epoch=$(usage_epoch_seconds "$updated_iso" "$fetched_ms")

  jq -cn --arg provider "$provider" \
    --arg defaultProvider "$default_provider" \
    --arg agentId "$agent_id" \
    --argjson updatedEpoch "${updated_epoch:-0}" \
    --argjson record "${record:-{\}}" \
    --argjson available "${available:-[]}" \
    --argjson providers "${providers:-[]}" \
    --argjson acct "${acct:-{\}}" '''
    ( [ $record.modelUsage // {} | to_entries[]
        | { model: .key,
            inputTokens: (.value.inputTokens // 0),
            outputTokens: (.value.outputTokens // 0),
            cacheTokens: ((.value.cacheReadInputTokens // 0) + (.value.cacheCreationInputTokens // 0)),
            tokens: ((.value.inputTokens // 0) + (.value.outputTokens // 0)
                     + (.value.cacheCreationInputTokens // 0)
                     + (.value.cacheReadInputTokens // 0)) } ]
      | sort_by(-.tokens) ) as $models
    | ( $models | map(.tokens) | add // 0 ) as $total
    | ( if ($provider != "" and ($providers | any(.id == $provider) | not))
        then ($providers + [{
          id: $provider,
          name: ($record.name // $provider),
          tier: ($record.tierLabel // ""),
          isDefault: ($provider == $defaultProvider),
          stale: ($record.limitsStale == true),
          statusText: ($record.usageStatusText // ""),
          todayTokens: ($record.todayTotalTokens // 0),
          todayPrompts: ($record.todayPrompts // 0),
          todaySessions: ($record.todaySessions // 0),
          sessionLimit: null,
          weeklyLimit: null,
          topPercent: null
        }])
        else $providers end ) as $shownProviders
    | { provider: $provider,
        defaultProvider: $defaultProvider,
        agentId: $agentId,
        isDefault: ($provider != "" and $provider == $defaultProvider),
        available: $available,
        providers: $shownProviders,
        totalTodayTokens: ($shownProviders | map(.todayTokens // 0) | add // 0),
        activeAccount: ($acct.active // ""),
        accountThreshold: ($acct.threshold // null),
        accounts: ($acct.accounts // []),
        name: ($record.name // ""),
        tier: ($record.tierLabel // ""),
        updatedAt: ($record.updatedAt // ""),
        updatedEpoch: $updatedEpoch,
        stale: ($record.limitsStale == true),
        statusText: ($record.usageStatusText // ""),
        authHelpText: ($record.authHelpText // ""),
        ready: ($record.ready // false),
        todayPrompts: ($record.todayPrompts // 0),
        todaySessions: ($record.todaySessions // 0),
        todayTokens: ($record.todayTotalTokens // 0),
        activeDays: ($record.activeDays // 0),
        prompts: ($record.totalPrompts // 0),
        sessions: ($record.totalSessions // 0),
        tokens: $total,
        balance: ($record.balance // null),
        spend: ($record.spend // null),
        limits: [ $record.limits[]? | { label: (.title // .label // ""),
                                        fullLabel: (.label // .title // ""),
                                        percent: ((.percent // 0) * 100 | round),
                                        resetsAt: (.resetsAt // "") } ],
        days: [ $record.recentDays[]? | { date: (.date // ""),
                                          tokens: (.messageCount // 0) } ],
        models: [ $models[] | . + { share: (if $total > 0
                                            then (.tokens / $total * 100 | round)
                                            else 0 end) } ] }'''
}

usage_cmd() {
  case ${1:-state} in
    state|poll) shift; usage_state "${1:-}" ;;
    # What --force is for: re-read everything and re-ask the provider(s).
    refresh) shift
      local provider=${1:-}
      if command -v omarchy-agent-usage-update >/dev/null 2>&1; then
        if [[ -n $provider ]]; then
          timeout 60 omarchy-agent-usage-update --force "$provider" >/dev/null 2>&1
        else
          # Refresh all currently ready providers so the overview table stays fresh.
          local ready=()
          mapfile -t ready < <(usage_ready_providers | jq -r '.[].id')
          if ((${#ready[@]})); then
            timeout 60 omarchy-agent-usage-update --force "${ready[@]}" >/dev/null 2>&1
          else
            timeout 60 omarchy-agent-usage-update --force >/dev/null 2>&1
          fi
        fi
      else
        [[ -n $provider ]] || provider=$(usage_provider)
        [[ -n $provider ]] || die "no agent usage provider on this machine"
        timeout 60 "omarchy-agent-usage-$provider" --force >/dev/null 2>&1
      fi ;;
    set-default) shift
      local provider=${1:-} agent
      agent=$(usage_agent_for_provider "$provider")
      [[ -n $agent ]] || die "cannot make '$provider' the default agent"
      if omarchy-default-agent --installed "$agent" >/dev/null 2>&1; then
        omarchy-default-agent --select "$agent" >/dev/null 2>&1 || die "could not set default agent"
      else
        setsid bash -lc "omarchy-default-agent $(printf '%q' "$agent")" >/dev/null 2>&1 &
        disown 2>/dev/null || true
      fi ;;
    launch) shift
      local provider=${1:-} agent
      agent=$(usage_agent_for_provider "$provider")
      [[ -n $agent ]] || die "no terminal harness for '$provider'"
      setsid -f omarchy-launch-floating-terminal-with-presentation \
        "omarchy-agent --agent $(printf '%q' "$agent")" >/dev/null 2>&1 ;;
    add-account) shift
      local provider=${1:-}
      if [[ -n $provider ]]; then
        setsid -f omarchy-launch-floating-terminal-with-presentation \
          "omarchy-agent-account-add $(printf '%q' "$provider")" >/dev/null 2>&1
      else
        setsid -f omarchy-launch-floating-terminal-with-presentation \
          "omarchy-agent-account-add" >/dev/null 2>&1
      fi ;;
    account-use) shift
      local provider=${1:-} account=${2:-}
      [[ -n $provider && -n $account ]] || die "usage: omacontrol usage account-use <provider> <account>"
      omarchy-agent-account-use "$provider" "$account" >/dev/null 2>&1 || die "could not switch account" ;;
    account-threshold) shift
      local provider=${1:-} percent=${2:-}
      [[ -n $provider && $percent =~ ^[0-9]+$ ]] || die "usage: omacontrol usage account-threshold <provider> <percent>"
      omarchy-agent-account-threshold "$provider" "$percent" >/dev/null 2>&1 || die "could not set threshold" ;;
    *) die "usage: omacontrol usage poll [provider]|refresh [provider]|set-default <provider>|launch <provider>|add-account [provider]|account-use <provider> <account>|account-threshold <provider> <percent>" ;;
  esac
}
