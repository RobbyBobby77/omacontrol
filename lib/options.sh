# Part of OmaControl. Sourced by bin/omacontrol; not run on its own.

# ------------------------------------------------- every Hyprland option
#
# The curated pages cover the settings people change; this covers the rest:
# every option Hyprland itself describes, with a control that fits it. Ported
# from Hyprtune, which this window replaced.
#
# Hyprland is the catalogue, so there is no list here to drift: `descriptions`
# names each option with its range and choices, and one batched `getoption`
# gives the live values. Not the description's own `current`, which is stale —
# it reported a white border over a two-colour gradient.
#
# What is set here lands where every other Hyprland setting from this window
# does: the generated omacontrol.lua, with the value found before the first
# change kept beside it, so it counts as changed, resets on its own and goes
# with Undo all. An option one of the pages already owns is handed to that
# page's setting rather than written twice.
#
# Store: .options[name] = { kind, value, lua }, .optionsOriginal[name] = value

# The jq that turns a getoption answer into what the page shows, and names
# its kind. Shared by the list and by the single read a write takes.
OPTIONS_JQ_DEFS='
  def hex2: [., 16] | "0123456789abcdef"[(.[0] / .[1] | floor):(.[0] / .[1] | floor) + 1]
                    + "0123456789abcdef"[(.[0] % .[1]):(.[0] % .[1]) + 1];
  def argb_rgba: ascii_downcase | "rgba(" + .[2:8] + .[0:2] + ")";
  def int_hex8: (if . < 0 then . + 4294967296 else . end) as $n
    | [24, 16, 8, 0] | map(($n / pow(2; .) | floor) % 256 | hex2) | join("");
  def kind($name; $desc):
    if has("bool") then "bool"
    elif has("gradient") then "gradient"
    elif has("css") then "gap"
    elif has("vec2") then "vec2"
    elif has("float") then "float"
    elif has("int") then
      (if ($name | test("(^|[:.])col\\.|color")) then "color"
       elif ($desc.map // null) != null then "enum" else "int" end)
    else "string" end;
  def shown($kind):
    if $kind == "bool" then .bool == true
    elif $kind == "int" or $kind == "enum" then (.int // 0)
    elif $kind == "float" then ((.float // 0) * 10000 | round) / 10000
    elif $kind == "color" then "rgba(" + ((.int // 0) | int_hex8 | .[2:8] + .[0:2]) + ")"
    elif $kind == "gradient" then
      ((.gradient // "") | split(" ")) as $p
      | ([$p[] | select(test("^[0-9a-fA-F]{8}$")) | argb_rgba]
         + ([$p[] | select(endswith("deg") and . != "0deg")]))
      | join(" ")
    elif $kind == "gap" then
      ((.css // "0") | split(" ")) as $p
      | if ($p | unique | length) == 1 then $p[0] else ($p | join(" ")) end
    elif $kind == "vec2" then ((.vec2 // [0, 0]) | map(tostring) | join(" "))
    else ((.str // "") | if . == "[[EMPTY]]" or . == "[[Auto]]" then "" else . end) end;
'

# keyword<TAB>key for every option a page already owns.
options_curated() {
  local key spec
  for key in $(hypr_keys); do
    spec=$(hypr_keyword "$key") || continue
    printf '%s\t%s\n' "${spec%% *}" "$key"
  done
}

options_list() {
  local dir desc live
  dir=$(mktemp -d) || { echo '[]'; return; }
  desc=$(capture hyprctl -j descriptions)
  [[ -n $desc ]] || { rm -rf "$dir"; echo '[]'; return; }
  printf '%s' "$desc" >"$dir/desc"
  live=$(capture hyprctl -j --batch "$(jq -r '[.[].name | "getoption " + .] | join(" ; ")' "$dir/desc")")
  # A few options answer "invalid type (internal error)" instead of JSON.
  grep '^{' <<<"$live" >"$dir/live"
  read_store >"$dir/store"
  options_curated >"$dir/curated"

  jq -c -n --slurpfile desc "$dir/desc" --slurpfile live "$dir/live" \
         --slurpfile store "$dir/store" --rawfile curated "$dir/curated" "$OPTIONS_JQ_DEFS"'
    ($live | INDEX(.option)) as $answers
    | ($store[0].options // {}) as $ours
    | ($curated | split("\n") | map(select(length > 0) | split("\t") | { (.[0]): .[1] }) | add // {}) as $pages
    | [ $desc[0][] | . as $d
        | ($answers[$d.name] // null) as $a
        | select($a != null)
        | ($a | kind($d.name; $d)) as $k
        | { name: $d.name,
            section: ($d.name | split(":")[0]),
            description: ($d.description // ""),
            kind: $k,
            min: $d.min, max: $d.max,
            choices: [($d.map // [])[] | to_entries[] | { value: .value, label: .key }],
            value: ($a | shown($k)),
            ours: ($ours | has($d.name)),
            page: ($pages[$d.name] // null) } ]
    | sort_by(.name)' 2>/dev/null || echo '[]'
  rm -rf "$dir"
}

# The live value of one option, as the page would show it.
option_now() {
  local name=$1 desc raw
  desc=$(capture hyprctl -j descriptions | jq -c --arg n "$name" '[.[] | select(.name == $n)][0] // empty')
  [[ -n $desc ]] || return 1
  raw=$(capture hyprctl -j getoption "$name")
  [[ $raw == \{* ]] || return 1
  jq -c --argjson d "$desc" "$OPTIONS_JQ_DEFS"'kind($d.name; $d) as $k | { kind: $k, value: shown($k), spec: $d }' <<<"$raw"
}

# The value as the Lua Hyprland is given, or a reason it is not one. Every
# check is against what Hyprland says the option takes.
option_literal() {
  local kind=$1 value=$2 spec=$3
  jq -n -r --arg kind "$kind" --arg v "$value" --argjson spec "$spec" '
    def luastr: gsub("\\\\"; "\\\\") | gsub("\""; "\\\"") | "\"" + . + "\"";
    def color: ascii_downcase | test("^(rgba\\([0-9a-f]{8}\\)|rgb\\([0-9a-f]{6}\\)|0x[0-9a-f]{8})$");
    def inrange($n):
      if ($spec.min != null and $n < $spec.min) or ($spec.max != null and $n > $spec.max)
      then error("takes a value from \($spec.min) to \($spec.max)") else $n end;
    ($v | gsub("^\\s+|\\s+$"; "")) as $t
    | if $kind == "bool" then
        (if $t == "true" or $t == "false" then $t else error("takes on or off") end)
      elif $kind == "int" or $kind == "enum" then
        # A choice can be named as Hyprland names it, not only numbered.
        ([($spec.map // [])[] | to_entries[] | select(.key | ascii_downcase == ($t | ascii_downcase)) | .value][0]) as $named
        | (if $named != null then $named
           elif $t | test("^-?[0-9]+$") | not then error(if $kind == "enum" then "is not one of its choices" else "takes a whole number" end)
           else ($t | tonumber) end)
        | . as $n
        | if $kind == "enum" and ([($spec.map // [])[] | to_entries[].value] | index($n)) == null
          then error("is not one of its choices") else $n end
        | inrange(.) | tostring
      elif $kind == "float" then
        (if $t | test("^-?[0-9]+(\\.[0-9]+)?$") | not then error("takes a number") else ($t | tonumber) end)
        | inrange(.) | tostring
      elif $kind == "color" then
        (if $t | color then ($t | ascii_downcase | luastr) else error("takes a colour like rgba(33ccffee)") end)
      elif $kind == "gradient" then
        ($t | split(" ") | map(select(length > 0))) as $p
        | (if ($p | length) > 0 and ($p[-1] | test("^-?[0-9]{1,3}deg$")) then ($p[-1] | rtrimstr("deg") | tonumber) else 0 end) as $angle
        | ($p | if $angle != 0 or ((.[-1] // "") | endswith("deg")) then .[:-1] else . end) as $cols
        | if ($cols | length) < 1 or ($cols | length) > 10 or ($cols | all(color) | not)
          then error("takes colours like rgba(33ccffee) rgba(00ff99ee) 45deg")
          elif ($cols | length) == 1 and $angle == 0 then ($cols[0] | ascii_downcase | luastr)
          else "{ colors = { " + ($cols | map(ascii_downcase | luastr) | join(", ")) + " }, angle = \($angle) }" end
      elif $kind == "gap" then
        ($t | split(" ") | map(select(length > 0))) as $p
        | if ($p | length) < 1 or ($p | length) > 4 or ($p | all(test("^[0-9]{1,4}$")) | not)
          then error("takes one number, or four for top, right, bottom and left")
          elif ($p | length) == 1 then $p[0]
          else ($p | if length == 2 then [.[0], .[1], .[0], .[1]] elif length == 3 then [.[0], .[1], .[2], .[1]] else . end)
               | "{ top = \(.[0]), right = \(.[1]), bottom = \(.[2]), left = \(.[3]) }" end
      elif $kind == "vec2" then
        ($t | split(" ") | map(select(length > 0))) as $p
        | if ($p | length) != 2 or ($p | all(test("^-?[0-9]{1,6}(\\.[0-9]{1,4})?$")) | not)
          then error("takes two numbers") else "{ \($p[0]), \($p[1]) }" end
      else
        (if ($t | length) > 500 or ($v | test("[\\u0000-\\u001f]")) then error("takes one line of text")
         else ($v | luastr) end)
      end' 2>&1
}

# general:col.active_border -> { general = { col = { active_border = X } } }
option_table() {
  local name=$1 literal=$2 part out=$2
  local -a parts
  IFS=':.' read -ra parts <<<"$name"
  for (( i = ${#parts[@]} - 1; i >= 0; i-- )); do
    part=${parts[i]//-/_}
    [[ $part =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || return 1
    out="{ $part = $out }"
  done
  printf '%s\n' "$out"
}

options_set() {
  local name=$1 value=$2 now kind spec literal table shown store original page
  [[ $name =~ ^[A-Za-z0-9_.:-]+$ ]] || die "'$name' is not a Hyprland option"

  # One the pages own goes through the page's own setting.
  page=$(options_curated | awk -F'\t' -v n="$name" '$1 == n { print $2; exit }')
  if [[ -n $page ]]; then hypr_set "$page" "$value"; return; fi

  now=$(option_now "$name") || die "'$name' is not a Hyprland option"
  kind=$(jq -r .kind <<<"$now")
  spec=$(jq -c .spec <<<"$now")
  literal=$(option_literal "$kind" "$value" "$spec") \
    || die "$name ${literal#jq: error (at <unknown>): }"
  table=$(option_table "$name" "$literal") || die "'$name' cannot be written as Lua"

  # As the page will show it, so the comparison with the original is like
  # with like: a colour typed in capitals is still the colour it was.
  case $kind in
    bool|int|enum|float) shown=$(jq -c -n --argjson v "$literal" '$v') ;;
    color|gradient) shown=$(jq -c -n --arg v "$value" '$v | ascii_downcase | gsub("\\s+"; " ") | ltrimstr(" ") | rtrimstr(" ")') ;;
    *) shown=$(jq -c -n --arg v "$value" '$v | gsub("\\s+"; " ") | ltrimstr(" ") | rtrimstr(" ")') ;;
  esac

  # Read before the write, with has(): see changed-and-reset.md.
  store=$(read_store)
  if jq -e --arg n "$name" '(.options // {}) | has($n)' <<<"$store" >/dev/null; then
    original=$(jq -c --arg n "$name" '(.optionsOriginal // {}) | if has($n) then .[$n] else null end' <<<"$store")
  else
    original=$(jq -c .value <<<"$now")
  fi

  if [[ $shown == "$original" ]]; then
    edit_store 'if .options then .options |= del(.[$n]) else . end
      | if .optionsOriginal then .optionsOriginal |= del(.[$n]) else . end' --arg n "$name"
    hyprctl reload >/dev/null 2>&1 || true
    return
  fi

  # Live first: what Hyprland refuses is not written down.
  local answer
  answer=$(capture hyprctl eval "hl.config($table)")
  [[ -z $answer || $answer == ok ]] || die "Hyprland refused $name: $answer"

  edit_store '.options = ((.options // {}) | .[$n] = { kind: $k, value: $v, lua: $l })
    | .optionsOriginal = ((.optionsOriginal // {}) | if has($n) then . else .[$n] = $o end)' \
    --arg n "$name" --arg k "$kind" --argjson v "$shown" --arg l "$literal" --argjson o "$original"
}

options_reset() {
  local name=$1
  if [[ $name == --all ]]; then
    edit_store '.options = {} | .optionsOriginal = {}'
  else
    jq -e --arg n "$name" '(.options // {}) | has($n)' <<<"$(read_store)" >/dev/null || return 0
    edit_store 'if .options then .options |= del(.[$n]) else . end
      | if .optionsOriginal then .optionsOriginal |= del(.[$n]) else . end' --arg n "$name"
  fi
  hyprctl reload >/dev/null 2>&1 || true
}

options_changed() {
  jq -c '[(.options // {}) | keys[] | "opt:" + .]' <<<"$(read_store)"
}

# Each under pcall, as Hyprtune wrote them: one value a later Hyprland stops
# accepting must not take the rest of the file down with it.
render_options_lua() {
  local store=$1 name literal table any=false
  # NUL-separated: @tsv would double every backslash in a Lua string.
  while IFS= read -r -d '' name && IFS= read -r -d '' literal; do
    [[ -n $name ]] || continue
    table=$(option_table "$name" "$literal") || continue
    if ! $any; then
      echo ""
      echo "-- Options set on the All settings page, each on its own so one Hyprland"
      echo "-- refuses cannot stop the rest of this file."
      any=true
    fi
    printf 'pcall(hl.config, %s)\n' "$table"
  done < <(jq -j '(.options // {}) | to_entries[] | .key, "\u0000", .value.lua, "\u0000"' <<<"$store")
}

options_cmd() {
  case ${1:-} in
    list) options_list ;;
    *) die "usage: omacontrol options list" ;;
  esac
}
