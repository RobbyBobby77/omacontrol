# Part of OmaControl. Sourced by bin/omacontrol; not run on its own.
#
# What the coding agent on this machine has been spending.
#
# None of it is computed here. `omarchy-agent-usage-<provider>` already
# collects the whole picture — local transcript stats, the provider's own
# authoritative rate limits, the fallbacks for machines with no transcripts —
# and `omarchy-agent-usage-update` writes each record under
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

# The ready providers already cached by Omarchy's own updater, plus any
# collector matched to the current default agent.
usage_ready_providers() {
  local file id name ready
  [[ -d $USAGE_CACHE_DIR ]] || { echo '[]'; return; }
  for file in "$USAGE_CACHE_DIR"/*.json; do
    [[ -r $file ]] || continue
    id=$(basename "$file" .json)
    jq -c --arg id "$id" 'select(.ready == true) | { id: $id, name: (.name // $id) }' "$file" 2>/dev/null
  done | jq -cs 'sort_by(.name | ascii_downcase)'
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
  ready_first=$(usage_ready_providers | jq -r '.[0].id // empty')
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

usage_state() {
  local requested=${1:-} provider record available providers acct
  if [[ -n $requested ]] && { [[ -r "$USAGE_CACHE_DIR/$requested.json" ]] || command -v "omarchy-agent-usage-$requested" >/dev/null 2>&1; }; then
    provider=$requested
  else
    provider=$(usage_provider)
  fi
  record=$(usage_record "$provider")
  providers=$(usage_ready_providers)
  available=$(usage_collectors | jq -Rc -s '[ split("\n")[] | select(length > 0) ]')
  acct=$(usage_accounts "$provider")

  jq -cn --arg provider "$provider" \
    --argjson record "${record:-{\}}" \
    --argjson available "${available:-[]}" \
    --argjson providers "${providers:-[]}" \
    --argjson acct "${acct:-{\}}" '''
    # Tokens rather than messages for the model table and the daily bars: a
    # message is not a unit of anything comparable — one can be a word or a
    # repository — and the limits the provider enforces are counted in tokens.
    ( [ $record.modelUsage // {} | to_entries[]
        | { model: .key,
            tokens: ((.value.inputTokens // 0) + (.value.outputTokens // 0)
                     + (.value.cacheCreationInputTokens // 0)
                     + (.value.cacheReadInputTokens // 0)) } ]
      | sort_by(-.tokens) ) as $models
    | ( $models | map(.tokens) | add // 0 ) as $total
    | ( if ($provider != "" and ($providers | any(.id == $provider) | not))
        then ($providers + [{ id: $provider, name: ($record.name // $provider) }])
        else $providers end ) as $shownProviders
    | { provider: $provider,
        available: $available,
        providers: $shownProviders,
        activeAccount: ($acct.active // ""),
        accountThreshold: ($acct.threshold // null),
        accounts: ($acct.accounts // []),
        name: ($record.name // ""),
        tier: ($record.tierLabel // ""),
        updatedAt: ($record.updatedAt // ""),
        statusText: ($record.usageStatusText // ""),
        ready: ($record.ready // false),
        prompts: ($record.totalPrompts // null),
        sessions: ($record.totalSessions // null),
        tokens: $total,
        limits: [ $record.limits[]? | { label: (.title // .label // ""),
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
    # What --force is for: re-read everything and re-ask the provider.
    refresh) shift
      local provider=${1:-}
      [[ -n $provider ]] || provider=$(usage_provider)
      [[ -n $provider ]] || die "no agent usage provider on this machine"
      if command -v omarchy-agent-usage-update >/dev/null 2>&1; then
        timeout 60 omarchy-agent-usage-update --force "$provider" >/dev/null 2>&1
      else
        timeout 60 "omarchy-agent-usage-$provider" --force >/dev/null 2>&1
      fi ;;
    account-use) shift
      local provider=${1:-} account=${2:-}
      [[ -n $provider && -n $account ]] || die "usage: omacontrol usage account-use <provider> <account>"
      omarchy-agent-account-use "$provider" "$account" >/dev/null 2>&1 || die "could not switch account" ;;
    account-threshold) shift
      local provider=${1:-} percent=${2:-}
      [[ -n $provider && $percent =~ ^[0-9]+$ ]] || die "usage: omacontrol usage account-threshold <provider> <percent>"
      omarchy-agent-account-threshold "$provider" "$percent" >/dev/null 2>&1 || die "could not set threshold" ;;
    *) die "usage: omacontrol usage poll [provider]|refresh [provider]|account-use <provider> <account>|account-threshold <provider> <percent>" ;;
  esac
}
