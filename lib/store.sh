# Part of OmaControl. Sourced by bin/omacontrol; not run on its own.

# ---------------------------------------------------------------- our store
#
# The store is written without a backup, because nothing else holds what is
# in it: the originals every reset puts back, the window and workspace rules,
# the settings of a widget taken out of the bar. So "could not read it" must
# never turn into "it was empty". Reading used to fall back to {} on any
# failure, and the next write then put {} plus one change over a store that
# had only timed out under load.
#
# Three answers, kept apart:
#   0  the store, one compact object ({} when there is no file yet)
#   1  could not be read: timed out, or is not a regular file
#   2  was read and is not one JSON object
store_load() {
  local raw doc
  [[ -e $STORE || -L $STORE ]] || { echo '{}'; return 0; }
  raw=$(read_file "$STORE") || return 1
  [[ -n ${raw//[[:space:]]/} ]] || { echo '{}'; return 0; }
  # jq prints the first object before it fails on whatever follows it, and
  # prints two lines for two objects, so the status and the line count both
  # have to agree before this is the store.
  doc=$(jq -ce 'if type == "object" then . else error("not an object") end' <<<"$raw" 2>/dev/null) \
    && [[ -n $doc && $doc != *$'\n'* ]] || return 2
  printf '%s\n' "$doc"
}

# For readers, which only ever want something to show: an unreadable store
# reads as empty here, and is protected where it is written.
read_store() {
  local doc
  doc=$(store_load) && { printf '%s\n' "$doc"; return 0; }
  echo '{}'
}

# Every write is read, change, replace — and the window is not the only
# writer: the news poll marks headlines read, and a detached plugin update or
# migration writes from outside it, so two at once used to lose one. The lock
# is held across the re-render as well, or a render that read the store before
# another write could land after it and leave the generated file a step
# behind. Re-entrant, because a render can itself record something.
STORE_LOCK_DEPTH=0
store_lock() {
  if (( STORE_LOCK_DEPTH > 0 )); then STORE_LOCK_DEPTH=$((STORE_LOCK_DEPTH + 1)); return 0; fi
  mkdir -p "$(dirname "$STORE")" || die "could not create $(dirname "$STORE")"
  exec {STORE_LOCK_FD}>>"$STORE.lock" || die "could not open $STORE.lock"
  flock -w 15 "$STORE_LOCK_FD" || { exec {STORE_LOCK_FD}>&-; die "the settings store is busy; nothing was changed"; }
  STORE_LOCK_DEPTH=1
}

store_unlock() {
  (( STORE_LOCK_DEPTH > 0 )) || return 0
  STORE_LOCK_DEPTH=$((STORE_LOCK_DEPTH - 1))
  (( STORE_LOCK_DEPTH == 0 )) && exec {STORE_LOCK_FD}>&-
  return 0
}

# The store as a writer must see it. A store that could not be read stops the
# write. One that is not JSON is kept beside itself, under a name that says
# when, and the write starts from nothing: what it held is still on disk to be
# recovered, and the window goes on working rather than refusing every change
# until someone finds the file by hand.
store_current() {
  local doc rc kept
  doc=$(store_load)
  rc=$?
  case $rc in
    0) printf '%s\n' "$doc" ;;
    1) die "could not read $STORE; nothing was changed" ;;
    *)
      kept="$STORE.broken-$(date +%Y%m%d-%H%M%S)"
      cp -p -- "$STORE" "$kept" 2>/dev/null || die "$STORE is not valid JSON and could not be kept aside; nothing was changed"
      echo "omacontrol: $STORE was not valid JSON; kept it as $kept and started a new one" >&2
      echo '{}' ;;
  esac
}

# Apply a jq filter to the store and write the result, under the lock. The
# result has to be one object: a filter that emits nothing, or two things,
# would otherwise be written as the whole store.
store_update() {
  local filter=$1 current next
  shift
  current=$(store_current) || exit 1
  next=$(jq -c "$filter" "$@" <<<"$current") || die "failed to update $STORE"
  jq -e 'type == "object"' >/dev/null 2>&1 <<<"$next" && [[ $next != *$'\n'* ]] \
    || die "failed to update $STORE: the change did not leave one object"
  write_file "$STORE" managed <<<"$next" || die "failed to write $STORE"
}

# jq-edit the store, then re-render the generated Hyprland config from it.
edit_store() {
  store_lock
  store_update "$@"
  render_managed
  store_unlock
}

# The same edit without the re-render, for the things the store remembers that
# no Hyprland config is derived from — which notices have been waved away, say.
# Going through edit_store for those would rewrite and reload the generated
# config to record that someone clicked an x.
note_store() {
  store_lock
  store_update "$@"
  store_unlock
}

store_get() { jq -r --arg k "$1" '.hypr[$k] // empty' <<<"$(read_store)"; }
