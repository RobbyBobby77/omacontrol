pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui
import "../ui" as Ui

// Injected by the window when the page is loaded: the state every
// row reads, and the calls every control makes.
//
// Mission-Center-style live system monitor: rolling Performance graphs for
// CPU, Memory, GPU, Disk I/O, and Network; a grouped Apps view; and a full
// filterable/sortable Processes manager (Flat or Tree) with pause/resume,
// priority, and process inspector.
Ui.SectionBody {
  id: page
  property var app: null

  // ---------------- view state ---------------------------------------------
  // Three views in the header: Performance (live graphs), Apps (rolled up by
  // program), and Processes (every PID, flat or tree).
  property string activeTab: "performance"
  property string activeResource: "cpu"
  property bool paused: false
  property string processView: "flat"    // "flat" | "tree"
  property string processSort: "cpu"     // "cpu" | "memory" | "pid" | "name" | "user"
  property bool processAsc: false
  property string appSort: "cpu"         // "cpu" | "memory" | "threads" | "name"
  property bool appAsc: false
  property string filterText: ""

  function sortAppsBy(key) {
    if (appSort === key) { appAsc = !appAsc; return }
    appSort = key
    appAsc = key === "name"
  }

  function sortProcessesBy(key) {
    if (processView === "tree") processView = "flat"
    if (processSort === key) { processAsc = !processAsc; return }
    processSort = key
    processAsc = (key === "name" || key === "pid" || key === "user")
  }

  readonly property var proc: app.processes !== undefined ? app.processes : ({})
  readonly property var cores: proc.cores !== undefined ? proc.cores : []
  readonly property var memory: proc.memory !== undefined ? proc.memory : ({})
  readonly property var load: proc.load !== undefined ? proc.load : ({})
  readonly property var gpu: proc.gpu !== undefined ? proc.gpu : ({ available: false })
  readonly property var diskIo: proc.diskIo !== undefined ? proc.diskIo : ({ readBps: 0, writeBps: 0, device: "" })
  readonly property var netIo: proc.netIo !== undefined ? proc.netIo : ({ rxBps: 0, txBps: 0, interface: "" })
  readonly property var summary: proc.summary !== undefined ? proc.summary : ({ processes: 0, threads: 0, running: 0 })
  readonly property var appsList: proc.apps !== undefined ? proc.apps : []
  readonly property var busiest: proc.busiest !== undefined ? proc.busiest : []
  readonly property var heaviest: proc.heaviest !== undefined ? proc.heaviest : []
  readonly property var tree: proc.tree !== undefined ? proc.tree : []

  // ---------------- rolling 60-second history (40 samples @ 1.5s) ----------
  readonly property int historyCap: 40
  property var cpuHistory: []
  property var memHistory: []
  property var gpuHistory: []
  property var diskReadHistory: []
  property var diskWriteHistory: []
  property var netRxHistory: []
  property var netTxHistory: []

  function pushSample(arr, val) {
    var next = arr ? arr.slice() : []
    next.push(Number(val || 0))
    if (next.length > historyCap) next = next.slice(next.length - historyCap)
    return next
  }

  function recordSample(d) {
    if (paused || !d || d.cpu === undefined) return
    cpuHistory = pushSample(cpuHistory, d.cpu)
    memHistory = pushSample(memHistory, d.memory ? d.memory.percent : 0)
    if (d.gpu && d.gpu.available === true)
      gpuHistory = pushSample(gpuHistory, d.gpu.percent)
    diskReadHistory = pushSample(diskReadHistory, d.diskIo ? d.diskIo.readBps : 0)
    diskWriteHistory = pushSample(diskWriteHistory, d.diskIo ? d.diskIo.writeBps : 0)
    netRxHistory = pushSample(netRxHistory, d.netIo ? d.netIo.rxBps : 0)
    netTxHistory = pushSample(netTxHistory, d.netIo ? d.netIo.txBps : 0)
  }

  Component.onCompleted: recordSample(app.processes)

  // Record a new point every time fresh telemetry arrives from the poller.
  Connections {
    target: page.app
    function onProcessesLiveChanged() {
      page.recordSample(page.app.processes)
    }
  }

  // ---------------- selection & folding ------------------------------------
  property int selectedPid: -1
  property string selectedAppKey: ""
  property var folds: ({})

  function folded(pid) {
    var key = String(pid)
    return folds[key] !== undefined ? folds[key] : pid === 2
  }

  function appKey(a) { return String(a.name || "") + "\n" + String(a.container || "") }

  function formatRate(bps) {
    var n = Number(bps || 0)
    if (n <= 0) return "0 B/s"
    return app.formatBytes(n) + "/s"
  }

  function percent(value) {
    var n = Number(value || 0)
    return (n > 0 && n < 0.1 ? "< 0.1" : n.toFixed(1)) + " %"
  }

  function cpuShare(value) { return Math.max(0, Math.min(1, Number(value || 0) / 100)) }
  function memoryShare(value) {
    var total = Number(memory.total || 0)
    return total > 0 ? Math.max(0, Math.min(1, Number(value || 0) / total)) : 0
  }

  function stateLabel(code) {
    switch (String(code || "")) {
      case "R": return "Running"
      case "S": return "Sleeping"
      case "D": return "Disk sleep"
      case "T": return "Stopped"
      case "Z": return "Zombie"
      case "I": return "Idle"
      default: return String(code || "")
    }
  }

  readonly property string dockerGlyph: "\uf308"
  function containerCell(name, container, extraTag) {
    var tag = container !== "" ? container : (extraTag || "")
    return { text: String(name || ""), strong: true, tag: tag,
             tagIcon: container !== "" ? dockerGlyph : "", tagIconColor: Ui.Palette.docker }
  }

  // ---------------- filtered / sorted lists --------------------------------
  readonly property string filterNeedle: filterText.trim().toLowerCase()

  readonly property var filteredApps: {
    var out = []
    for (var i = 0; i < appsList.length; i++) {
      var a = appsList[i]
      if (filterNeedle !== "") {
        var hay = (String(a.name || "") + " " + String(a.container || "") + " " + String(a.user || "")).toLowerCase()
        if (hay.indexOf(filterNeedle) === -1) continue
      }
      out.push(a)
    }
    var dir = appAsc ? 1 : -1
    out.sort(function(x, y) {
      if (appSort === "memory") return (Number(x.memory) - Number(y.memory)) * dir
      if (appSort === "threads") return (Number(x.threads || 0) - Number(y.threads || 0)) * dir
      if (appSort === "name") return String(x.name).localeCompare(String(y.name)) * dir
      return (Number(x.cpu) - Number(y.cpu)) * dir || (Number(y.memory) - Number(x.memory))
    })
    return out
  }

  readonly property int selectedAppRow: {
    if (selectedAppKey === "") return -1
    for (var i = 0; i < filteredApps.length; i++)
      if (appKey(filteredApps[i]) === selectedAppKey) return i
    return -1
  }
  readonly property var selectedApp: selectedAppRow >= 0 ? filteredApps[selectedAppRow] : null

  readonly property var shownProcesses: {
    var out = []
    if (processView === "tree" && filterNeedle === "") {
      var hideBelow = -1
      for (var i = 0; i < tree.length; i++) {
        var p = tree[i]
        if (hideBelow >= 0) {
          if (p.depth > hideBelow) continue
          hideBelow = -1
        }
        out.push(p)
        if (p.parent === true && folded(p.pid)) hideBelow = p.depth
      }
      return out
    }
    for (var j = 0; j < tree.length; j++) {
      var q = tree[j]
      if (filterNeedle !== "") {
        var hay = (String(q.pid) + " " + String(q.name || "") + " " + String(q.user || "")
                   + " " + String(q.container || "") + " " + String(q.cmdline || "")).toLowerCase()
        if (hay.indexOf(filterNeedle) === -1) continue
      }
      out.push(q)
    }
    var dir = processAsc ? 1 : -1
    out.sort(function(a, b) {
      if (processSort === "memory") return (Number(a.memory) - Number(b.memory)) * dir
      if (processSort === "pid") return (Number(a.pid) - Number(b.pid)) * dir
      if (processSort === "name") return String(a.name).localeCompare(String(b.name)) * dir
      if (processSort === "user") return String(a.user || "").localeCompare(String(b.user || "")) * dir
      return (Number(a.cpu) - Number(b.cpu)) * dir || (Number(b.memory) - Number(a.memory))
    })
    return out
  }

  readonly property int selectedRow: {
    for (var i = 0; i < shownProcesses.length; i++)
      if (shownProcesses[i].pid === selectedPid) return i
    return -1
  }
  readonly property var selected: selectedRow >= 0 ? shownProcesses[selectedRow] : null

  readonly property var inspectorLayout: [
    { key: "pid", label: "PID / Parent" },
    { key: "user", label: "User" },
    { key: "state", label: "State · Nice" },
    { key: "threads", label: "Threads" },
    { key: "cmd", label: "Command", span: 4, small: true }
  ]
  readonly property var inspectorValues: selected === null ? ({}) : ({
    pid: selected.pid + " (ppid " + selected.ppid + ")",
    user: String(selected.user || ""),
    state: stateLabel(selected.state) + " · nice " + (selected.nice || 0),
    threads: String(selected.threads || 1),
    cmd: selected.cmdline ? String(selected.cmdline) : String(selected.name)
  })

  // ---------------- header & timer -----------------------------------------
  readonly property string headerNote: {
    var parts = []
    if (proc.cpu !== undefined && proc.cpu !== null) parts.push("CPU " + proc.cpu + "%")
    if (memory.percent !== undefined) parts.push("RAM " + memory.percent + "%")
    if (summary.processes > 0) parts.push(summary.processes + " procs")
    if (paused) parts.push("Paused")
    return parts.join(" · ")
  }

  property Component headerControl: Component {
    Row {
      spacing: Style.space(6)

      Ui.Chip {
        text: "Performance"
        on: page.activeTab === "performance"
        onClicked: page.activeTab = "performance"
      }

      Ui.Chip {
        text: "Apps"
        on: page.activeTab === "apps"
        onClicked: page.activeTab = "apps"
      }

      Ui.Chip {
        text: "Processes"
        on: page.activeTab === "processes"
        onClicked: page.activeTab = "processes"
      }

      Ui.Chip {
        text: page.paused ? "Resume" : "Pause"
        on: page.paused
        onClicked: page.paused = !page.paused
      }
    }
  }

  Timer {
    interval: 1500
    running: page.app.shown && !page.paused
    repeat: true
    triggeredOnStart: true
    onTriggered: page.app.pollProcesses()
  }

  // =========================================================================
  // TAB 1 — PERFORMANCE (Mission Center style live graphs & telemetry)
  // =========================================================================

  // Resource selector strip: 4 or 5 live sparkline cards across the top.
  Ui.SettingGroup {
    visible: !searchEmpty && page.activeTab === "performance"

    RowLayout {
      width: parent.width
      spacing: Style.space(8)

      // CPU card
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: Style.space(118)
        radius: Ui.Palette.cardRadius
        color: page.activeResource === "cpu" ? Ui.Palette.tint(0.14) : Ui.Palette.card
        border.width: page.activeResource === "cpu" ? Style.space(1.5) : Style.spacing.hairline
        border.color: page.activeResource === "cpu" ? Ui.Palette.accent : Ui.Palette.divider

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: page.activeResource = "cpu"
        }

        Column {
          anchors.fill: parent
          anchors.margins: Style.space(10)
          spacing: Style.space(4)

          Row {
            width: parent.width
            Text {
              textFormat: Text.PlainText
              text: "CPU"
              color: Ui.Palette.muted
              font.family: Ui.Palette.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
            }
          }

          Text {
            textFormat: Text.PlainText
            text: page.proc.cpu !== undefined && page.proc.cpu !== null ? page.proc.cpu + " %" : "\u2014"
            color: Ui.Palette.foreground
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.heading
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            elide: Text.ElideRight
            text: {
              var p = []
              if (page.proc.cpuFreqGhz !== undefined && page.proc.cpuFreqGhz !== null)
                p.push(Number(page.proc.cpuFreqGhz).toFixed(2) + " GHz")
              if (page.proc.temperature !== undefined && page.proc.temperature !== null)
                p.push(page.proc.temperature + " \u00b0C")
              return p.join(" · ")
            }
            color: Ui.Palette.muted
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.caption
          }

          Ui.LiveGraph {
            width: parent.width
            height: Style.space(28)
            mini: true
            samples: page.cpuHistory
            ceiling: 100
          }
        }
      }

      // Memory card
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: Style.space(118)
        radius: Ui.Palette.cardRadius
        color: page.activeResource === "memory" ? Ui.Palette.tint(0.14) : Ui.Palette.card
        border.width: page.activeResource === "memory" ? Style.space(1.5) : Style.spacing.hairline
        border.color: page.activeResource === "memory" ? Ui.Palette.accent : Ui.Palette.divider

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: page.activeResource = "memory"
        }

        Column {
          anchors.fill: parent
          anchors.margins: Style.space(10)
          spacing: Style.space(4)

          Text {
            textFormat: Text.PlainText
            text: "MEMORY"
            color: Ui.Palette.muted
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            text: page.memory.used !== undefined ? page.app.formatBytes(page.memory.used) : "\u2014"
            color: Ui.Palette.foreground
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.heading
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            elide: Text.ElideRight
            text: page.memory.total !== undefined
              ? (page.memory.percent + "% of " + page.app.formatBytes(page.memory.total)) : ""
            color: Ui.Palette.muted
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.caption
          }

          Ui.LiveGraph {
            width: parent.width
            height: Style.space(28)
            mini: true
            samples: page.memHistory
            ceiling: 100
          }
        }
      }

      // GPU card (shown when a GPU sensor is readable)
      Rectangle {
        visible: page.gpu.available === true
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: Style.space(118)
        radius: Ui.Palette.cardRadius
        color: page.activeResource === "gpu" ? Ui.Palette.tint(0.14) : Ui.Palette.card
        border.width: page.activeResource === "gpu" ? Style.space(1.5) : Style.spacing.hairline
        border.color: page.activeResource === "gpu" ? Ui.Palette.accent : Ui.Palette.divider

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: page.activeResource = "gpu"
        }

        Column {
          anchors.fill: parent
          anchors.margins: Style.space(10)
          spacing: Style.space(4)

          Text {
            textFormat: Text.PlainText
            text: "GPU"
            color: Ui.Palette.muted
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            text: page.gpu.percent !== undefined ? page.gpu.percent + " %" : "\u2014"
            color: Ui.Palette.foreground
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.heading
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            elide: Text.ElideRight
            text: {
              var p = []
              if (page.gpu.temp !== null && page.gpu.temp !== undefined) p.push(page.gpu.temp + " \u00b0C")
              if (page.gpu.powerWatts !== null && page.gpu.powerWatts !== undefined) p.push(page.gpu.powerWatts + " W")
              return p.join(" · ")
            }
            color: Ui.Palette.muted
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.caption
          }

          Ui.LiveGraph {
            width: parent.width
            height: Style.space(28)
            mini: true
            samples: page.gpuHistory
            ceiling: 100
          }
        }
      }

      // Disk I/O card
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: Style.space(118)
        radius: Ui.Palette.cardRadius
        color: page.activeResource === "disk" ? Ui.Palette.tint(0.14) : Ui.Palette.card
        border.width: page.activeResource === "disk" ? Style.space(1.5) : Style.spacing.hairline
        border.color: page.activeResource === "disk" ? Ui.Palette.accent : Ui.Palette.divider

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: page.activeResource = "disk"
        }

        Column {
          anchors.fill: parent
          anchors.margins: Style.space(10)
          spacing: Style.space(4)

          Text {
            textFormat: Text.PlainText
            text: "DISK"
            color: Ui.Palette.muted
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            text: page.formatRate(Number(page.diskIo.readBps || 0) + Number(page.diskIo.writeBps || 0))
            color: Ui.Palette.foreground
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.heading
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            elide: Text.ElideRight
            text: page.diskIo.device ? String(page.diskIo.device) : "Block I/O"
            color: Ui.Palette.muted
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.caption
          }

          Ui.LiveGraph {
            width: parent.width
            height: Style.space(28)
            mini: true
            autoScale: true
            ceiling: 1048576
            samples: page.diskReadHistory
            secondary: page.diskWriteHistory
          }
        }
      }

      // Network I/O card
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: Style.space(118)
        radius: Ui.Palette.cardRadius
        color: page.activeResource === "network" ? Ui.Palette.tint(0.14) : Ui.Palette.card
        border.width: page.activeResource === "network" ? Style.space(1.5) : Style.spacing.hairline
        border.color: page.activeResource === "network" ? Ui.Palette.accent : Ui.Palette.divider

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: page.activeResource = "network"
        }

        Column {
          anchors.fill: parent
          anchors.margins: Style.space(10)
          spacing: Style.space(4)

          Text {
            textFormat: Text.PlainText
            text: "NETWORK"
            color: Ui.Palette.muted
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            text: page.formatRate(Number(page.netIo.rxBps || 0) + Number(page.netIo.txBps || 0))
            color: Ui.Palette.foreground
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.heading
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            elide: Text.ElideRight
            text: page.netIo.interface ? String(page.netIo.interface) : "Interface"
            color: Ui.Palette.muted
            font.family: Ui.Palette.fontFamily
            font.pixelSize: Style.font.caption
          }

          Ui.LiveGraph {
            width: parent.width
            height: Style.space(28)
            mini: true
            autoScale: true
            ceiling: 131072
            samples: page.netRxHistory
            secondary: page.netTxHistory
          }
        }
      }
    }
  }

  // Main detail graph + telemetry card for the selected resource.
  readonly property var resourceFactLayout: {
    if (activeResource === "memory") return [
      { key: "used", label: "In use" },
      { key: "available", label: "Available" },
      { key: "cached", label: "Cached" },
      { key: "swap", label: "Swap" }
    ]
    if (activeResource === "gpu") return [
      { key: "util", label: "Utilization" },
      { key: "vram", label: "VRAM" },
      { key: "gtt", label: "Shared memory" },
      { key: "thermals", label: "Temp · Power · Clock" }
    ]
    if (activeResource === "disk") return [
      { key: "read", label: "Read speed" },
      { key: "write", label: "Write speed" },
      { key: "device", label: "Active drive" },
      { key: "combined", label: "Total throughput" }
    ]
    if (activeResource === "network") return [
      { key: "rx", label: "Download" },
      { key: "tx", label: "Upload" },
      { key: "iface", label: "Interface" },
      { key: "combined", label: "Total throughput" }
    ]
    return [
      { key: "util", label: "Utilization" },
      { key: "speed", label: "Speed" },
      { key: "temp", label: "Temperature" },
      { key: "load", label: "Load (1 / 5 / 15m)" },
      { key: "procs", label: "Processes" },
      { key: "threads", label: "Threads" },
      { key: "cores", label: "Logical cores" },
      { key: "uptime", label: "Uptime" }
    ]
  }

  readonly property var resourceFactValues: {
    if (activeResource === "memory") return {
      used: memory.used !== undefined ? app.formatBytes(memory.used) + " (" + memory.percent + "%)" : "\u2014",
      available: memory.available !== undefined ? app.formatBytes(memory.available) : "\u2014",
      cached: memory.cached !== undefined ? app.formatBytes(memory.cached) : "\u2014",
      swap: memory.swapTotal !== undefined && Number(memory.swapTotal) > 0
        ? app.formatBytes(memory.swap) + " / " + app.formatBytes(memory.swapTotal) : "None"
    }
    if (activeResource === "gpu") {
      var tp = []
      if (gpu.temp !== null && gpu.temp !== undefined) tp.push(gpu.temp + " \u00b0C")
      if (gpu.powerWatts !== null && gpu.powerWatts !== undefined) tp.push(gpu.powerWatts + " W")
      if (gpu.clockMhz !== null && gpu.clockMhz !== undefined) tp.push(gpu.clockMhz + " MHz")
      return {
        util: gpu.percent !== undefined ? gpu.percent + " %" : "\u2014",
        vram: Number(gpu.vramTotal || 0) > 0
          ? app.formatBytes(gpu.vramUsed) + " / " + app.formatBytes(gpu.vramTotal) : "\u2014",
        gtt: Number(gpu.gttTotal || 0) > 0
          ? app.formatBytes(gpu.gttUsed) + " / " + app.formatBytes(gpu.gttTotal) : "\u2014",
        thermals: tp.length > 0 ? tp.join(" · ") : "\u2014"
      }
    }
    if (activeResource === "disk") return {
      read: formatRate(diskIo.readBps),
      write: formatRate(diskIo.writeBps),
      device: diskIo.device ? String(diskIo.device) : "\u2014",
      combined: formatRate(Number(diskIo.readBps || 0) + Number(diskIo.writeBps || 0))
    }
    if (activeResource === "network") return {
      rx: formatRate(netIo.rxBps),
      tx: formatRate(netIo.txBps),
      iface: netIo.interface ? String(netIo.interface) : "\u2014",
      combined: formatRate(Number(netIo.rxBps || 0) + Number(netIo.txBps || 0))
    }
    return {
      util: proc.cpu !== undefined && proc.cpu !== null ? proc.cpu + " %" : "\u2014",
      speed: proc.cpuFreqGhz !== undefined && proc.cpuFreqGhz !== null
        ? Number(proc.cpuFreqGhz).toFixed(2) + " GHz" : "\u2014",
      temp: proc.temperature !== undefined && proc.temperature !== null ? proc.temperature + " \u00b0C" : "\u2014",
      load: load.one !== undefined
        ? [load.one, load.five, load.fifteen].map(function(v) { return Number(v).toFixed(2) }).join(" / ") : "\u2014",
      procs: summary.processes !== undefined
        ? String(summary.processes) + (Number(summary.running || 0) > 0 ? " (" + summary.running + " running)" : "")
        : "\u2014",
      threads: summary.threads !== undefined ? String(summary.threads) : "\u2014",
      cores: load.cores !== undefined ? String(load.cores) : "\u2014",
      uptime: load.uptime !== undefined ? app.formatDuration(load.uptime) : "\u2014"
    }
  }

  Ui.SettingGroup {
    framed: true
    visible: !searchEmpty && page.activeTab === "performance"
    title: {
      if (page.activeResource === "memory") return "Memory — " + (page.memory.total !== undefined ? page.app.formatBytes(page.memory.total) : "")
      if (page.activeResource === "gpu") return "GPU — " + (page.gpu.name ? String(page.gpu.name) : "Graphics")
      if (page.activeResource === "disk") return "Disk I/O — " + (page.diskIo.device ? String(page.diskIo.device) : "Storage")
      if (page.activeResource === "network") return "Network — " + (page.netIo.interface ? String(page.netIo.interface) : "Interface")
      return "CPU — " + (page.load.cores !== undefined ? page.load.cores + " threads" : "Processor")
    }
    note: {
      if (page.activeResource === "disk") return "Solid line: Read · Dashed line: Write"
      if (page.activeResource === "network") return "Solid line: Download · Dashed line: Upload"
      return "60-second rolling utilization"
    }

    Ui.LiveGraph {
      id: mainGraph
      width: parent.width
      implicitHeight: Style.space(175)
      height: implicitHeight
      capacity: page.historyCap
      autoScale: page.activeResource === "disk" || page.activeResource === "network"
      ceiling: page.activeResource === "disk" ? 1048576 : (page.activeResource === "network" ? 131072 : 100)
      samples: {
        if (page.activeResource === "memory") return page.memHistory
        if (page.activeResource === "gpu") return page.gpuHistory
        if (page.activeResource === "disk") return page.diskReadHistory
        if (page.activeResource === "network") return page.netRxHistory
        return page.cpuHistory
      }
      secondary: {
        if (page.activeResource === "disk") return page.diskWriteHistory
        if (page.activeResource === "network") return page.netTxHistory
        return []
      }
      topLabel: autoScale ? page.formatRate(effectiveMax) : "100 %"
      bottomLabel: "60 s"
    }

    // Per-core bar strip right under the CPU graph so a single pinned core
    // is impossible to miss.
    Column {
      width: parent.width
      visible: page.activeResource === "cpu" && page.cores.length > 0
      spacing: Style.space(6)

      Text {
        textFormat: Text.PlainText
        text: "LOGICAL CORES"
        color: Ui.Palette.muted
        font.family: Ui.Palette.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
        font.letterSpacing: 0.6
      }

      Row {
        id: coreBars
        width: parent.width
        height: Style.space(26)
        spacing: Style.space(3)

        Repeater {
          model: page.cores

          Rectangle {
            id: coreSlot
            required property var modelData
            width: (coreBars.width - (page.cores.length - 1) * coreBars.spacing) / Math.max(1, page.cores.length)
            height: coreBars.height
            radius: Style.space(2)
            color: Ui.Palette.shade(0.10)

            Rectangle {
              anchors.bottom: parent.bottom
              width: parent.width
              height: Math.max(Style.spacing.hairline,
                               parent.height * Math.max(0, Math.min(100, Number(coreSlot.modelData))) / 100)
              radius: parent.radius
              color: Number(coreSlot.modelData) >= 85 ? Ui.Palette.urgent : Ui.Palette.accent
            }
          }
        }
      }
    }

    Ui.Divider {}

    Ui.FactGrid {
      layout: page.resourceFactLayout
      values: page.resourceFactValues
    }
  }

  // Quick Top Movers on Performance tab (top 5 CPU + top 5 Memory) — click
  // any row to jump straight into Apps with that app selected.
  Ui.SettingGroup {
    title: "Heaviest right now"
    visible: !searchEmpty && page.activeTab === "performance"

    RowLayout {
      width: parent.width
      spacing: Style.space(12)

      Ui.DataTable {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignTop
        columns: [
          { title: "Top CPU", weight: 1.5 },
          { title: "CPU", weight: 1.2 }
        ]
        emptyNote: "Nothing to report."
        rows: {
          var out = []
          var list = page.busiest.slice(0, 5)
          for (var i = 0; i < list.length; i++) {
            var p = list[i]
            out.push({ cells: [
              page.containerCell(p.name, p.container, ""),
              { text: page.percent(p.value), meter: page.cpuShare(p.value) }
            ] })
          }
          return out
        }
        onActivated: function(index) {
          var list = page.busiest.slice(0, 5)
          if (index < 0 || index >= list.length) return
          page.selectedAppKey = page.appKey(list[index])
          page.activeTab = "apps"
        }
      }

      Ui.DataTable {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignTop
        columns: [
          { title: "Top Memory", weight: 1.5 },
          { title: "Memory", weight: 1.2 }
        ]
        emptyNote: "Nothing to report."
        rows: {
          var out = []
          var list = page.heaviest.slice(0, 5)
          for (var i = 0; i < list.length; i++) {
            var p = list[i]
            out.push({ cells: [
              page.containerCell(p.name, p.container, ""),
              { text: page.app.formatBytes(p.value), meter: page.memoryShare(p.value) }
            ] })
          }
          return out
        }
        onActivated: function(index) {
          var list = page.heaviest.slice(0, 5)
          if (index < 0 || index >= list.length) return
          page.selectedAppKey = page.appKey(list[index])
          page.activeTab = "apps"
        }
      }
    }
  }

  // =========================================================================
  // TAB 2 — APPS (Mission Center grouped application view)
  // =========================================================================
  Ui.SettingGroup {
    visible: !searchEmpty && page.activeTab === "apps"

    RowLayout {
      width: parent.width
      spacing: Style.space(8)

      TextField {
        id: appFilterField
        Layout.fillWidth: true
        placeholderText: "Filter apps\u2026"
        foreground: Ui.Palette.foreground
        accent: Ui.Palette.accent
        text: page.filterText
        onTextChanged: if (text !== page.filterText) page.filterText = text
      }

      Ui.Chip { text: "CPU"; on: page.appSort === "cpu"; onClicked: page.sortAppsBy("cpu") }
      Ui.Chip { text: "Memory"; on: page.appSort === "memory"; onClicked: page.sortAppsBy("memory") }
      Ui.Chip { text: "Name"; on: page.appSort === "name"; onClicked: page.sortAppsBy("name") }
    }

    Row {
      spacing: Style.space(8)

      Ui.Chip {
        enabled: page.selectedApp !== null
        opacity: enabled ? 1 : 0.4
        text: page.selectedApp !== null
          ? "End " + page.selectedApp.name + (Number(page.selectedApp.count) > 1 ? " (" + page.selectedApp.count + ")" : "")
          : "End app"
        onClicked: if (page.selectedApp !== null) page.app.run(["processes", "end"].concat(page.selectedApp.pids.map(String)))
      }

      Ui.Chip {
        enabled: page.selectedApp !== null
        opacity: enabled ? 1 : 0.4
        text: "Force quit"
        onClicked: if (page.selectedApp !== null) page.app.run(["processes", "kill"].concat(page.selectedApp.pids.map(String)))
      }
    }

    Ui.DataTable {
      id: appsTable
      columns: [
        { title: "Application", weight: 2.4, sort: "name" },
        { title: "Threads", weight: 0.8, align: "right", sort: "threads" },
        { title: "CPU", weight: 1.3, sort: "cpu" },
        { title: "Memory", weight: 1.3, sort: "memory" }
      ]
      sortKey: page.appSort
      sortAscending: page.appAsc
      onSortRequested: function(key) { page.sortAppsBy(key) }
      currentRow: page.selectedAppRow
      emptyNote: page.filterNeedle !== "" ? "No apps match that filter." : "Nothing to report."
      rows: {
        var out = []
        for (var i = 0; i < page.filteredApps.length; i++) {
          var a = page.filteredApps[i]
          var procTag = Number(a.count) > 1 ? (a.count + " procs") : ""
          out.push({ cells: [
            page.containerCell(a.name, a.container, procTag),
            { text: String(a.threads || 0), align: "right" },
            { text: page.percent(a.cpu), meter: page.cpuShare(a.cpu), warn: Number(a.cpu) >= 50 },
            { text: page.app.formatBytes(a.memory), meter: page.memoryShare(a.memory), warn: page.memoryShare(a.memory) >= 0.5 }
          ] })
        }
        return out
      }
      onActivated: function(index) {
        if (index >= 0 && index < page.filteredApps.length)
          page.selectedAppKey = page.appKey(page.filteredApps[index])
        appsTable.currentRow = Qt.binding(function() { return page.selectedAppRow })
      }
    }
  }

  // =========================================================================
  // TAB 3 — PROCESSES (Full process list & tree + inspector + controls)
  // =========================================================================
  Ui.SettingGroup {
    visible: !searchEmpty && page.activeTab === "processes"

    RowLayout {
      width: parent.width
      spacing: Style.space(8)

      TextField {
        id: procFilterField
        Layout.fillWidth: true
        placeholderText: "Filter by name, PID, user, or command\u2026"
        foreground: Ui.Palette.foreground
        accent: Ui.Palette.accent
        text: page.filterText
        onTextChanged: if (text !== page.filterText) page.filterText = text
      }

      Ui.Chip { text: "Flat"; on: page.processView === "flat"; onClicked: page.processView = "flat" }
      Ui.Chip { text: "Tree"; on: page.processView === "tree"; onClicked: page.processView = "tree" }
    }

    Row {
      spacing: Style.space(6)
      visible: page.processView === "flat" || page.filterNeedle !== ""

      Ui.Chip { text: "CPU"; on: page.processSort === "cpu"; onClicked: page.sortProcessesBy("cpu") }
      Ui.Chip { text: "Memory"; on: page.processSort === "memory"; onClicked: page.sortProcessesBy("memory") }
      Ui.Chip { text: "PID"; on: page.processSort === "pid"; onClicked: page.sortProcessesBy("pid") }
      Ui.Chip { text: "Name"; on: page.processSort === "name"; onClicked: page.sortProcessesBy("name") }
    }

    Row {
      spacing: Style.space(6)

      Ui.Chip {
        enabled: page.selected !== null
        opacity: enabled ? 1 : 0.4
        text: page.selected !== null ? "End " + page.selected.name : "End process"
        onClicked: if (page.selected !== null) page.app.run(["processes", "end", String(page.selected.pid)])
      }

      Ui.Chip {
        enabled: page.selected !== null
        opacity: enabled ? 1 : 0.4
        text: "Force quit"
        onClicked: if (page.selected !== null) page.app.run(["processes", "kill", String(page.selected.pid)])
      }

      Ui.Chip {
        enabled: page.selected !== null
        opacity: enabled ? 1 : 0.4
        text: page.selected !== null && page.selected.state === "T" ? "Resume" : "Pause"
        onClicked: if (page.selected !== null) {
          page.app.run(["processes", page.selected.state === "T" ? "resume" : "pause", String(page.selected.pid)])
        }
      }

      Ui.Chip {
        enabled: page.selected !== null
        opacity: enabled ? 1 : 0.4
        text: "Nice +10"
        onClicked: if (page.selected !== null) page.app.run(["processes", "renice", String(page.selected.pid), "10"])
      }

      Ui.Chip {
        enabled: page.selected !== null
        opacity: enabled ? 1 : 0.4
        text: "Normal"
        onClicked: if (page.selected !== null) page.app.run(["processes", "renice", String(page.selected.pid), "0"])
      }
    }

    // Selected process inspector card
    Rectangle {
      visible: page.selected !== null
      width: parent.width
      implicitHeight: inspectorGrid.implicitHeight + Style.space(20)
      radius: Ui.Palette.cardRadius
      color: Ui.Palette.card
      border.width: Style.spacing.hairline
      border.color: Ui.Palette.divider

      Ui.FactGrid {
        id: inspectorGrid
        anchors.fill: parent
        anchors.margins: Style.space(10)
        layout: page.inspectorLayout
        values: page.inspectorValues
      }
    }

    Ui.DataTable {
      id: processTable
      columns: [
        { title: "PID", weight: 0.7, align: "right", sort: "pid" },
        { title: "Process", weight: 2.6, sort: "name" },
        { title: "User", weight: 0.9, sort: "user" },
        { title: "CPU", weight: 1.1, sort: "cpu" },
        { title: "Memory", weight: 1.1, sort: "memory" }
      ]
      sortKey: (page.processView === "flat" || page.filterNeedle !== "") ? page.processSort : ""
      sortAscending: page.processAsc
      onSortRequested: function(key) { page.sortProcessesBy(key) }
      currentRow: page.selectedRow
      emptyNote: page.filterNeedle !== "" ? "No processes match that filter." : "Nothing to report."
      rows: {
        var useTree = page.processView === "tree" && page.filterNeedle === ""
        function cpuOf(p) { return useTree && p.parent === true && page.folded(p.pid) ? p.treeCpu : p.cpu }
        function memoryOf(p) { return useTree && p.parent === true && page.folded(p.pid) ? p.treeMemory : p.memory }

        var out = []
        for (var i = 0; i < page.shownProcesses.length; i++) {
          var p = page.shownProcesses[i]
          var cpu = Number(cpuOf(p))
          var mem = Number(memoryOf(p))
          var nameCell = {
            text: String(p.name || ""),
            strong: true,
            tag: p.container !== "" ? p.container : (p.state === "T" ? "Paused" : ""),
            tagIcon: p.container !== "" ? page.dockerGlyph : "",
            tagIconColor: Ui.Palette.docker
          }
          if (useTree) {
            nameCell.tree = { depth: p.depth, lines: p.lines, last: p.last,
                              folded: p.parent === true ? page.folded(p.pid) : undefined }
          }
          out.push({ cells: [
            { text: String(p.pid), align: "right" },
            nameCell,
            { text: String(p.user || "") },
            { text: page.percent(cpu), meter: page.cpuShare(cpu), warn: cpu >= 50 },
            { text: page.app.formatBytes(mem), meter: page.memoryShare(mem), warn: page.memoryShare(mem) >= 0.5 }
          ] })
        }
        return out
      }
      onActivated: function(index) {
        if (index >= 0 && index < page.shownProcesses.length) page.selectedPid = page.shownProcesses[index].pid
        processTable.currentRow = Qt.binding(function() { return page.selectedRow })
      }
      onFoldRequested: function(index) {
        if (index < 0 || index >= page.shownProcesses.length) return
        var pid = page.shownProcesses[index].pid
        var next = {}
        for (var key in page.folds) next[key] = page.folds[key]
        next[String(pid)] = !page.folded(pid)
        page.folds = next
      }
    }
  }
}
