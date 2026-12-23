# Part of OmaControl. Sourced by bin/omacontrol; not run on its own.
#
# System monitor telemetry and process control: CPU (overall, per-core,
# frequency, temperature), memory (used, cached, available, swap), GPU
# (utilization, VRAM/GTT, temperature, power, clock), live disk I/O, live
# network throughput, grouped apps, and the full process list/tree.
#
# None of this joins the state document — it is true for about a second, and
# the page polls it while it is on screen.

# Paired 0.25 s sample of /proc/stat (overall + per-core), /proc/diskstats,
# and /proc/net/dev in a single sleep so adding disk and network graphs costs
# zero extra wall-clock time.
processes_rates() {
  local s1 d1 n1 s2 d2 n2
  s1=$(awk '/^cpu/ { idle = $5 + $6; total = 0; for (i = 2; i <= NF; i++) total += $i; print $1, idle, total }' /proc/stat 2>/dev/null)
  d1=$(awk '$3 ~ /^(nvme[0-9]+n[0-9]+|sd[a-z]+|vd[a-z]+|mmcblk[0-9]+)$/ { print $3, $6, $10 }' /proc/diskstats 2>/dev/null)
  n1=$(awk 'NR > 2 { sub(/^[ \t]+/, ""); split($0, a, /:[ \t]*/); iface = a[1]; if (iface == "" || iface == "lo") next; split(a[2], b, /[ \t]+/); print iface, b[1], b[9] }' /proc/net/dev 2>/dev/null)

  sleep 0.25

  s2=$(awk '/^cpu/ { idle = $5 + $6; total = 0; for (i = 2; i <= NF; i++) total += $i; print $1, idle, total }' /proc/stat 2>/dev/null)
  d2=$(awk '$3 ~ /^(nvme[0-9]+n[0-9]+|sd[a-z]+|vd[a-z]+|mmcblk[0-9]+)$/ { print $3, $6, $10 }' /proc/diskstats 2>/dev/null)
  n2=$(awk 'NR > 2 { sub(/^[ \t]+/, ""); split($0, a, /:[ \t]*/); iface = a[1]; if (iface == "" || iface == "lo") next; split(a[2], b, /[ \t]+/); print iface, b[1], b[9] }' /proc/net/dev 2>/dev/null)

  local cpu_json disk_json net_json
  cpu_json=$(emit_json "$(awk '
    NR == FNR { idle[$1] = $2; total[$1] = $3; next }
    {
      dt = $3 - total[$1]; di = $2 - idle[$1]
      pct = (dt > 0) ? (1 - di / dt) * 100 : 0
      if (pct < 0) pct = 0
      if (pct > 100) pct = 100
      if ($1 == "cpu") overall = sprintf("%.0f", pct)
      else cores[++nc] = sprintf("%.0f", pct)
    }
    END {
      if (overall == "") overall = "null"
      printf "{\"cpu\":%s,\"cores\":[", overall
      for (i = 1; i <= nc; i++) printf "%s%s", (i > 1 ? "," : ""), cores[i]
      printf "]}\n"
    }' <(printf '%s\n' "$s1") <(printf '%s\n' "$s2"))" '{"cpu":null,"cores":[]}')

  # /proc/diskstats counts 512-byte sectors; multiply by 512 / 0.25 = 2048.
  disk_json=$(emit_json "$(awk '
    NR == FNR { r[$1] = $2; w[$1] = $3; next }
    {
      dr = ($2 - r[$1]) * 2048
      dw = ($3 - w[$1]) * 2048
      if (dr < 0) dr = 0
      if (dw < 0) dw = 0
      tr += dr; tw += dw
      if (dr + dw > best || active == "") { best = dr + dw; active = $1 }
    }
    END {
      gsub(/"/, "", active)
      printf "{\"readBps\":%.0f,\"writeBps\":%.0f,\"device\":\"%s\"}\n", tr, tw, active
    }' <(printf '%s\n' "$d1") <(printf '%s\n' "$d2"))" '{"readBps":0,"writeBps":0,"device":""}')

  # /proc/net/dev counts bytes; divide by 0.25 = multiply by 4.
  net_json=$(emit_json "$(awk '
    NR == FNR { rx[$1] = $2; tx[$1] = $3; next }
    # Skip virtual docker/veth/bridge interfaces when a real NIC exists so
    # container loopback traffic is not double-counted.
    $1 ~ /^(veth|br-|docker|virbr)/ { next }
    {
      drx = ($2 - rx[$1]) * 4
      dtx = ($3 - tx[$1]) * 4
      if (drx < 0) drx = 0
      if (dtx < 0) dtx = 0
      trx += drx; ttx += dtx
      if (drx + dtx > best || (best == 0 && ($2 + $3) > best_total)) {
        best = drx + dtx; best_total = $2 + $3; iface = $1
      }
    }
    END {
      gsub(/"/, "", iface)
      printf "{\"rxBps\":%.0f,\"txBps\":%.0f,\"interface\":\"%s\"}\n", trx, ttx, iface
    }' <(printf '%s\n' "$n1") <(printf '%s\n' "$n2"))" '{"rxBps":0,"txBps":0,"interface":""}')

  jq -cn --argjson cpu "$cpu_json" --argjson disk "$disk_json" --argjson net "$net_json" \
    '{ cpu: $cpu.cpu, cores: $cpu.cores, diskIo: $disk, netIo: $net }'
}

processes_cpu_freq() {
  awk '/^cpu MHz/ { s += $4; n++ } END { if (n > 0) printf "%.2f", (s / n) / 1000; else printf "null" }' /proc/cpuinfo 2>/dev/null
}

processes_memory() {
  awk '
    /^MemTotal:/ { total = $2 }
    /^MemFree:/ { free = $2 }
    /^MemAvailable:/ { avail = $2 }
    /^Buffers:/ { buffers = $2 }
    /^Cached:/ { cached = $2 }
    /^SReclaimable:/ { sreclaim = $2 }
    /^SwapTotal:/ { swaptotal = $2 }
    /^SwapFree:/ { swapfree = $2 }
    END {
      if (total <= 0) { print "{}"; exit }
      # /proc/meminfo is in kibibytes; everything the window formats is bytes.
      used = total - avail
      if (used < 0) used = 0
      cache_total = buffers + cached + sreclaim
      printf "{\"total\":%d,\"used\":%d,\"available\":%d,\"cached\":%d,\"free\":%d,\"swap\":%d,\"swapTotal\":%d,\"percent\":%.0f}\n",
        total * 1024, used * 1024, avail * 1024, cache_total * 1024, free * 1024,
        (swaptotal - swapfree) * 1024, swaptotal * 1024, (used / total) * 100
    }' /proc/meminfo
}

processes_load() {
  local cores
  cores=$(nproc 2>/dev/null || echo 1)
  awk -v cores="$cores" -v uptime="$(cut -d. -f1 /proc/uptime)" '
    { printf "{\"one\":%s,\"five\":%s,\"fifteen\":%s,\"cores\":%s,\"uptime\":%s}\n",
        $1, $2, $3, cores, uptime }' /proc/loadavg
}

# GPU telemetry: NVIDIA via nvidia-smi when present, else AMD/Intel DRM sysfs.
processes_gpu() {
  if command -v nvidia-smi >/dev/null 2>&1; then
    local nv
    nv=$(capture nvidia-smi --query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw,clocks.gr --format=csv,noheader,nounits | head -n1)
    if [[ -n $nv ]]; then
      emit_json "$(awk -F', *' '{
        name = $1; gsub(/"/, "", name)
        printf "{\"available\":true,\"name\":\"%s\",\"percent\":%s,\"vramUsed\":%.0f,\"vramTotal\":%.0f,\"gttUsed\":0,\"gttTotal\":0,\"temp\":%s,\"powerWatts\":%s,\"clockMhz\":%s}\n",
          name, ($2+0), ($3+0)*1048576, ($4+0)*1048576, ($5 ~ /^[0-9.]+$/ ? int($5+0.5) : "null"), ($6 ~ /^[0-9.]+$/ ? sprintf("%.1f",$6) : "null"), ($7 ~ /^[0-9.]+$/ ? int($7+0.5) : "null")
      }' <<<"$nv")" '{"available":false}'
      return
    fi
  fi

  local card busy vram_u vram_t gtt_u gtt_t temp power freq hw name=""
  for card in /sys/class/drm/card[0-9]/device; do
    [[ -r $card/gpu_busy_percent ]] || continue
    busy=$(cat "$card/gpu_busy_percent" 2>/dev/null)
    vram_u=$(cat "$card/mem_info_vram_used" 2>/dev/null || echo 0)
    vram_t=$(cat "$card/mem_info_vram_total" 2>/dev/null || echo 0)
    gtt_u=$(cat "$card/mem_info_gtt_used" 2>/dev/null || echo 0)
    gtt_t=$(cat "$card/mem_info_gtt_total" 2>/dev/null || echo 0)
    temp="null"; power="null"; freq="null"
    for hw in "$card"/hwmon/hwmon*; do
      [[ -d $hw ]] || continue
      if [[ -r $hw/temp1_input ]]; then
        temp=$(awk '{ printf "%.0f", $1 / 1000 }' "$hw/temp1_input" 2>/dev/null || echo null)
      fi
      if [[ -r $hw/power1_average ]]; then
        power=$(awk '{ printf "%.1f", $1 / 1000000 }' "$hw/power1_average" 2>/dev/null || echo null)
      elif [[ -r $hw/power1_input ]]; then
        power=$(awk '{ printf "%.1f", $1 / 1000000 }' "$hw/power1_input" 2>/dev/null || echo null)
      fi
      if [[ -r $hw/freq1_input ]]; then
        freq=$(awk '{ printf "%.0f", $1 / 1000000 }' "$hw/freq1_input" 2>/dev/null || echo null)
      fi
      break
    done
    # Friendly GPU name from lspci if available, else hwmon driver name.
    if command -v lspci >/dev/null 2>&1; then
      local pci_slot
      pci_slot=$(basename "$(readlink -f "$card" 2>/dev/null)")
      name=$(capture lspci -s "${pci_slot#0000:}" 2>/dev/null | sed -nE 's/^[^:]+: [^:]+: (.*)/\1/p' | sed 's/ (rev .*//' | head -n1)
    fi
    [[ -n $name ]] || name=$(cat "$card"/hwmon/hwmon*/name 2>/dev/null | head -n1)
    jq -cn \
      --arg name "${name:-GPU}" \
      --argjson percent "${busy:-0}" \
      --argjson vramUsed "${vram_u:-0}" \
      --argjson vramTotal "${vram_t:-0}" \
      --argjson gttUsed "${gtt_u:-0}" \
      --argjson gttTotal "${gtt_t:-0}" \
      --argjson temp "${temp:-null}" \
      --argjson powerWatts "${power:-null}" \
      --argjson clockMhz "${freq:-null}" \
      '{ available: true, name: $name, percent: $percent,
         vramUsed: $vramUsed, vramTotal: $vramTotal,
         gttUsed: $gttUsed, gttTotal: $gttTotal,
         temp: $temp, powerWatts: $powerWatts, clockMhz: $clockMhz }'
    return
  done

  echo '{"available":false}'
}

# CPU per process, as `pid<TAB>percent of the whole machine`.
#
# `top` and not `ps`. ps reports the average over a process's whole life, so a
# browser that pinned a core an hour ago outranks the one doing it right now,
# which is the opposite of what the page is for. top's second frame is
# measured against its first, so it is the CPU of the moment; the first frame
# is ps's number and is thrown away.
#
# Divided by the core count, the way btop shows it: top calls a thread that
# fills one core 100 %, which on sixteen cores is 6 % of the machine, and the
# card above the lists is a share of the machine.
processes_cpu_by_pid() {
  local cores
  cores=$(nproc 2>/dev/null || echo 1)
  capture top -b -n 2 -d 0.2 -w 512 \
    | awk -v cores="$cores" '
        /^ *PID/ { frame++; next }
        frame == 2 && NF >= 12 {
          cpu = $9; gsub(",", ".", cpu)
          if (cpu + 0 > 0) printf "%s\t%.2f\n", $1, cpu / cores
        }'
}

# Every process, as:
# `pid<TAB>ppid<TAB>bytes<TAB>cpu seconds<TAB>user<TAB>state<TAB>nice<TAB>threads<TAB>name<TAB>cmdline`.
#
# Fixed-width columns, because a command name can hold a space ("Web Content")
# and would otherwise shift every field after it.
processes_table() {
  capture ps -eo pid:10=,ppid:10=,rss:12=,times:12=,user:20=,stat:6=,ni:5=,nlwp:6=,comm:64=,args= \
    | awk '
        {
          pid = substr($0, 1, 10) + 0
          ppid = substr($0, 12, 10) + 0
          rss = substr($0, 23, 12) + 0
          seconds = substr($0, 36, 12) + 0
          user = substr($0, 49, 20); gsub(/^ +| +$/, "", user)
          stat = substr($0, 70, 6); gsub(/^ +| +$/, "", stat)
          ni = substr($0, 77, 5); gsub(/^ +| +$/, "", ni)
          if (ni == "-" || ni == "") ni = 0
          nlwp = substr($0, 83, 6) + 0
          comm = substr($0, 90, 64); sub(/ +$/, "", comm)
          raw_args = substr($0, 155); sub(/^ +/, "", raw_args)
          name = comm
          if (comm == "MainThread" || comm ~ /^\..*-wr/) {
            n = split(raw_args, args, " ")
            for (i = 1; i <= n; i++) {
              if (args[i] ~ /^-/) continue
              m = split(args[i], part, "/")
              if (part[m] != "" && part[m] !~ /^(node|python[0-9.]*|bash|sh|zsh|env)$/) { name = part[m]; break }
            }
          }
          gsub(/\t/, " ", name)
          gsub(/\t/, " ", raw_args)
          if (length(raw_args) > 160) raw_args = substr(raw_args, 1, 160)
          printf "%d\t%d\t%d\t%d\t%s\t%s\t%d\t%d\t%s\t%s\n",
            pid, ppid, rss * 1024, seconds, user, substr(stat, 1, 1), ni + 0, nlwp, name, raw_args
        }'
}

# Which Docker container each process belongs to, as `pid<TAB>container`.
processes_containers() {
  local scopes=(/sys/fs/cgroup/system.slice/docker-*.scope)
  [[ -e ${scopes[0]} ]] || return 0
  command -v docker >/dev/null 2>&1 || return 0

  local -A names=()
  local id name scope pid
  while read -r id name; do
    [[ -n $id ]] && names[$id]=$name
  done < <(capture_for 2 docker ps --no-trunc --format '{{.ID}} {{.Names}}')

  for scope in "${scopes[@]}"; do
    id=${scope##*/docker-}
    id=${id%.scope}
    name=${names[$id]:-}
    [[ -n $name && -r $scope/cgroup.procs ]] || continue
    while read -r pid; do
      [[ -n $pid ]] && printf '%s\t%s\n' "$pid" "$name"
    done <"$scope/cgroup.procs"
  done
}

# Joins the live CPU sample, process table, and container map into:
# - summary: total process count, thread count, running count
# - tree: flat reading-order tree with subtree totals + rich per-process fields
# - apps: every program rolled up by (name, container) with count, cpu, memory
# - busiest / heaviest: top 10 by CPU and memory (kept for compatibility)
processes_build() {
  local cpu=$1 table=$2 containers=$3
  [[ -n $table ]] || { echo '{}'; return; }

  emit_json "$(awk -F'\t' '
      FILENAME == ARGV[1] { cpu[$1] = $2; next }
      FILENAME == ARGV[2] { ctr[$1] = $2; next }
      NF >= 9 {
        printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n",
          $1, $2, (cpu[$1] == "" ? 0 : cpu[$1]), $3, $4, $5, $6, $7, $8, $9, ctr[$1], $10
      }
    ' <(printf '%s\n' "$cpu") <(printf '%s\n' "$containers") <(printf '%s\n' "$table") \
    | jq -Rc -s --argjson self "$$" '
      [ split("\n")[] | select(length > 0) | split("\t")
        | { pid: (.[0] | tonumber), ppid: (.[1] | tonumber), cpu: (.[2] | tonumber),
            memory: (.[3] | tonumber), seconds: (.[4] | tonumber), user: (.[5] // ""),
            state: (.[6] // ""), nice: (.[7] | tonumber? // 0),
            threads: (.[8] | tonumber? // 1), name: (.[9] // ""),
            container: (.[10] // ""), cmdline: (.[11] // "") } ] as $all
      | ($all | map({ key: (.pid | tostring), value: . }) | from_entries) as $by
      | ($all | map(select(.pid != $self)) | group_by(.ppid)
         | map({ key: (.[0].ppid | tostring), value: (map(.pid) | sort) }) | from_entries) as $kids

      | def subtree($pid; $depth; $lines; $last):
          $by[$pid | tostring] as $p
          | ($kids[$pid | tostring] // []) as $children
          | ($children | length) as $n
          | (if $depth > 0 then $lines + [$last | not] else $lines end) as $through
          | [ range(0; $n) as $i | subtree($children[$i]; $depth + 1; $through; $i == $n - 1) ] as $below
          | [ $p + { depth: $depth, lines: $lines, last: $last, parent: ($n > 0),
                     treeCpu: ($p.cpu + ([ $below[][0].treeCpu ] | add // 0)),
                     treeMemory: ($p.memory + ([ $below[][0].treeMemory ] | add // 0)) } ]
            + [ $below[][] ];

      [ $all[] | select(.pid != $self and ($by[.ppid | tostring] == null)) | .pid ] | sort
      | [ .[] | subtree(.; 0; []; true)[] ] as $tree

      | [ $tree | group_by([.name, .container])[]
          | { name: .[0].name,
              container: .[0].container,
              user: .[0].user,
              count: length,
              threads: (map(.threads) | add // 0),
              cpu: ((map(.cpu) | add // 0) * 100 | round / 100),
              memory: (map(.memory) | add // 0),
              seconds: (map(.seconds) | add // 0),
              pids: map(.pid) } ] as $grouped

      | def heaviest($key):
          $grouped | map({ name, container, value: .[$key], seconds, pids })
          | sort_by(-.value, -.seconds) | .[0:10] | map(del(.seconds));

      { summary: {
          processes: ($tree | length),
          threads: ($tree | map(.threads) | add // 0),
          running: ($tree | map(select(.state == "R")) | length)
        },
        tree: ($tree | map(del(.seconds))),
        apps: ($grouped | sort_by(-.cpu, -.memory, -.seconds) | .[0:80] | map(del(.seconds))),
        busiest: heaviest("cpu"),
        heaviest: heaviest("memory") }
    ' 2>/dev/null)" '{}'
}

processes_state() {
  par_begin || { echo '{}'; return; }
  par_run rates processes_rates
  par_run freq processes_cpu_freq
  par_run memory processes_memory
  par_run load processes_load
  par_run temp processes_temperature
  par_run gpu processes_gpu
  par_run sample processes_cpu_by_pid
  par_run table processes_table
  par_run containers processes_containers
  par_wait

  local rates freq memory load temp gpu list gpu_default='{"available":false}'
  rates=$(emit_json "$(par_get rates '{}')" '{}')
  freq=$(par_get freq null)
  memory=$(par_get memory '{}')
  load=$(par_get load '{}')
  temp=$(par_get temp null)
  gpu=$(emit_json "$(par_get gpu "$gpu_default")" "$gpu_default")
  list=$(processes_build "$(par_get sample)" "$(par_get table)" "$(par_get containers)")
  par_end

  # The tree goes in on stdin. On a busy machine it passes 128 KiB, and the
  # kernel refuses any one argv or environment string longer than that, so as
  # an --argjson it failed the whole read with "Argument list too long" and the
  # page drew nothing.
  printf '%s' "${list:-{\}}" | jq -c \
    --argjson rates "${rates:-{\}}" \
    --argjson freq "${freq:-null}" \
    --argjson memory "${memory:-{\}}" \
    --argjson load "${load:-{\}}" \
    --argjson temperature "${temp:-null}" \
    --argjson gpu "${gpu:-$gpu_default}" \
    '. as $list
     | { cpu: ($rates.cpu // null),
         cpuFreqGhz: $freq,
         cores: ($rates.cores // []),
         memory: $memory,
         load: $load,
         temperature: $temperature,
         gpu: $gpu,
         diskIo: ($rates.diskIo // { readBps: 0, writeBps: 0, device: "" }),
         netIo: ($rates.netIo // { rxBps: 0, txBps: 0, interface: "" }),
         summary: ($list.summary // { processes: 0, threads: 0, running: 0 }),
         apps: ($list.apps // []),
         tree: ($list.tree // []),
         busiest: ($list.busiest // []),
         heaviest: ($list.heaviest // []) }'
}

# Whatever the machine is willing to call the CPU's temperature. Nothing at all
# on a machine with no such sensor, which the page renders as nothing rather
# than as zero degrees.
processes_temperature() {
  local degrees
  degrees=$(capture sensors -j 2>/dev/null \
    | jq -r '[ to_entries[] | select(.key | test("coretemp|k10temp|zenpower"))
               | .value | to_entries[] | select(.key | test("Package|Tctl|Tdie"))
               | .value | to_entries[] | select(.key | endswith("_input")) | .value ]
             | first // empty | round' 2>/dev/null)
  # Rounded by jq, not by printf '%.0f': bash's printf reads the number in the
  # reader's locale, so under es_CO "51.375" is not a number, it printed
  # "51null", and the whole page came back empty.
  [[ -n ${degrees:-} ]] && printf '%s' "$degrees" || printf 'null'
}

# A row in the top lists is every process of one program, so ending it ends
# all of them. Each is signalled on its own: one that exited since the poll
# is not a reason to leave the rest running.
processes_signal() {
  local signal=$1 verb=$2 pid failed=0
  shift 2
  (( $# > 0 )) || die "usage: omacontrol processes $verb <pid>..."
  for pid in "$@"; do
    [[ $pid =~ ^[0-9]+$ ]] || die "not a process: $pid"
  done
  for pid in "$@"; do
    kill "-$signal" "$pid" 2>/dev/null || failed=$((failed + 1))
  done
  (( failed < $# )) || die "could not $verb $*"
}

processes_cmd() {
  case ${1:-state} in
    state|poll) processes_state ;;
    # TERM and not KILL: a process asked to stop can save what it was doing,
    # and a settings window is not the place that decides it may not.
    end) shift; processes_signal TERM end "$@" ;;
    kill) shift; processes_signal KILL kill "$@" ;;
    pause) shift; processes_signal STOP pause "$@" ;;
    resume) shift; processes_signal CONT resume "$@" ;;
    renice) shift; [[ -n ${1:-} && -n ${2:-} ]] || die "usage: omacontrol processes renice <pid> <nice>"
      renice -n "$2" -p "$1" >/dev/null 2>&1 || die "could not renice $1" ;;
    *) die "usage: omacontrol processes state|poll|end|kill|pause|resume <pid>...|renice <pid> <nice>" ;;
  esac
}
