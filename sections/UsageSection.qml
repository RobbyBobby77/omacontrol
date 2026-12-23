pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import "../ui" as Ui

// Injected by the window when the page is loaded: the state every
// row reads, and the calls every control makes.
//
// What the coding agents on this machine have been spending. None of it is
// computed here or in lib/: `omarchy-agent-usage-<provider>` already collects
// the whole picture and prints it as one record, and Omarchy's own agents
// panel reads exactly that. A second opinion about someone's rate limits is
// worse than no opinion.
Ui.SectionBody {
  id: page
  property var app: null

  readonly property var usage: app.usage !== undefined ? app.usage : ({})
  readonly property var limits: usage.limits !== undefined ? usage.limits : []
  readonly property var days: usage.days !== undefined ? usage.days : []
  readonly property var models: usage.models !== undefined ? usage.models : []
  readonly property var providers: usage.providers !== undefined ? usage.providers : []
  readonly property var accounts: usage.accounts !== undefined ? usage.accounts : []
  readonly property var balance: usage.balance !== undefined ? usage.balance : null
  readonly property var spend: usage.spend !== undefined ? usage.spend : null
  readonly property string currentProvider: usage.provider !== undefined ? String(usage.provider) : ""
  readonly property string agentId: usage.agentId !== undefined ? String(usage.agentId) : ""
  readonly property bool isDefault: usage.isDefault === true

  readonly property int currentProviderIndex: {
    for (var i = 0; i < providers.length; i++)
      if (String(providers[i].id) === currentProvider) return i
    return -1
  }

  readonly property real busiestDay: {
    var top = 0
    for (var i = 0; i < days.length; i++) top = Math.max(top, Number(days[i].tokens))
    return top
  }

  // The provider gives an instant; what the reader wants is how long they
  // have. Anything past a day becomes a local date and time, because "in 31
  // hours" is arithmetic they would then have to do themselves.
  function resetWording(iso) {
    var at = Date.parse(iso)
    if (isNaN(at)) return ""
    var minutes = Math.round((at - Date.now()) / 60000)
    if (minutes <= 0) return "now"
    if (minutes < 90) return "in " + minutes + " min"
    if (minutes < 1440) return "in " + Math.round(minutes / 60) + " h"
    return Qt.formatDateTime(new Date(at), "ddd HH:mm")
  }

  function shortReset(iso) {
    var at = Date.parse(iso)
    if (isNaN(at)) return ""
    var minutes = Math.round((at - Date.now()) / 60000)
    if (minutes <= 0) return "now"
    if (minutes < 90) return minutes + "m"
    if (minutes < 1440) return Math.round(minutes / 60) + "h"
    return Qt.formatDateTime(new Date(at), "ddd")
  }

  function limitSummary(lim) {
    if (!lim) return "\u2014"
    var pct = Number(lim.percent || 0)
    var reset = shortReset(lim.resetsAt || "")
    return pct + "%" + (reset !== "" ? " · " + reset : "")
  }

  function updatedWording() {
    var epoch = Number(usage.updatedEpoch || 0)
    if (epoch > 0) return "Updated " + app.formatWhen(epoch)
    return ""
  }

  function formatMoney(amount, currency) {
    var n = Number(amount)
    if (isNaN(n)) return "\u2014"
    var cur = String(currency || "USD").toUpperCase()
    var sym = cur === "USD" ? "$" : (cur === "EUR" ? "\u20ac" : (cur === "GBP" ? "\u00a3" : (cur === "CNY" ? "\u00a5" : cur + " ")))
    return sym + n.toFixed(2)
  }

  readonly property string headerNote: {
    if (providers.length > 1) {
      var parts = [providers.length + " active agents"]
      var todayAll = Number(usage.totalTodayTokens || 0)
      if (todayAll > 0) parts.push(app.formatTokens(todayAll) + " tokens today")
      return parts.join(" · ")
    }
    if (usage.name === undefined || usage.name === "") return ""
    var single = [String(usage.name)]
    if (usage.tier !== undefined && String(usage.tier) !== "") single.push(String(usage.tier))
    return single.join(" · ")
  }

  property Component headerControl: Component {
    Row {
      spacing: Style.space(8)

      Ui.Chip {
        text: "Add account\u2026"
        onClicked: {
          page.app.run(["usage", "add-account"])
          page.app.hide()
        }
      }

      Ui.Chip {
        text: page.app.usageRefreshing ? "Refreshing\u2026" : "Refresh"
        enabled: !page.app.usageRefreshing
        onClicked: page.app.refreshUsage()
      }
    }
  }

  // Limits move while you watch them, and the whole reason to open this page
  // is to find out whether you are about to run into one.
  Timer {
    interval: 30000
    running: page.app.shown
    repeat: true
    triggeredOnStart: true
    onTriggered: page.app.pollUsage()
  }

  Ui.SettingGroup {
    visible: !searchEmpty && page.currentProvider === "" && page.providers.length === 0

    Ui.ReadingRow {
      label: "No agent usage to report"
      description: "Sign in to a coding agent with Add account above, or run a session to start collecting usage."
    }
  }

  // When more than one agent is active on this machine, compare their current
  // windows side by side so you can see who has headroom left in one glance.
  // Clicking any row opens its detailed breakdown below.
  Ui.SettingGroup {
    title: "Active agents"
    visible: !searchEmpty && page.providers.length > 1

    Ui.DataTable {
      columns: [
        { title: "Agent", weight: 1.6 },
        { title: "Session", weight: 1.8 },
        { title: "Weekly", weight: 1.8 },
        { title: "Today", weight: 1.0, align: "right" }
      ]
      navigable: true
      currentRow: page.currentProviderIndex
      actionLabel: "Inspect"
      rows: {
        var out = []
        for (var i = 0; i < page.providers.length; i++) {
          var p = page.providers[i]
          var sLim = p.sessionLimit
          var wLim = p.weeklyLimit
          var tag = p.isDefault === true ? "Default" : (p.tier ? String(p.tier) : "")
          var todayText = Number(p.todayTokens || 0) > 0
            ? page.app.formatTokens(p.todayTokens)
            : (Number(p.todayPrompts || 0) > 0
               ? Number(p.todayPrompts) + (Number(p.todayPrompts) === 1 ? " prompt" : " prompts")
               : "\u2014")
          out.push({ cells: [
            { text: String(p.name || p.id), strong: true, tag: tag },
            sLim
              ? { text: page.limitSummary(sLim), meter: Number(sLim.percent) / 100, warn: Number(sLim.percent) >= 80 }
              : { text: p.statusText ? String(p.statusText) : "\u2014" },
            wLim
              ? { text: page.limitSummary(wLim), meter: Number(wLim.percent) / 100, warn: Number(wLim.percent) >= 80 }
              : { text: "\u2014" },
            { text: todayText, align: "right" }
          ] })
        }
        return out
      }
      onActivated: function(index) {
        if (index >= 0 && index < page.providers.length)
          page.app.pollUsage(String(page.providers[index].id))
      }
    }
  }

  // Focused agent hero — names the agent, its plan, default state, and when
  // its limits were last read, with direct actions to open it or make it the
  // default coding agent.
  Ui.HeroCard {
    visible: page.app.searching !== true && page.currentProvider !== ""
    glyph: "\uf201"
    title: (page.usage.name ? String(page.usage.name) : page.currentProvider)
      + (page.usage.tier ? " · " + String(page.usage.tier) : "")
    subtitle: {
      var parts = []
      if (page.isDefault) parts.push("Default coding agent")
      var when = page.updatedWording()
      if (when !== "") parts.push(when)
      if (page.usage.stale === true) parts.push("cached limits")
      return parts.join(" · ")
    }

    Row {
      spacing: Style.space(8)

      Ui.Chip {
        visible: page.agentId !== "" && !page.isDefault
        text: "Make default"
        onClicked: page.app.run(["usage", "set-default", page.currentProvider])
      }

      Ui.Chip {
        visible: page.agentId !== ""
        text: "Open"
        onClicked: {
          page.app.run(["usage", "launch", page.currentProvider])
          page.app.hide()
        }
      }
    }
  }

  // Collector status / stale-limit notice when something needs attention.
  Ui.SettingGroup {
    framed: true
    visible: !searchEmpty && page.currentProvider !== ""
      && ((page.usage.statusText !== undefined && String(page.usage.statusText) !== "")
          || (page.usage.authHelpText !== undefined && String(page.usage.authHelpText) !== ""))

    Ui.NoticeRow {
      glyph: "\uf071"
      urgent: page.usage.stale === true
      label: page.usage.statusText ? String(page.usage.statusText) : "Sign-in needed"
      description: page.usage.authHelpText ? String(page.usage.authHelpText) : ""
      actionText: "Sign in\u2026"
      onTriggered: {
        page.app.run(["usage", "add-account", page.currentProvider])
        page.app.hide()
      }
    }
  }

  // At-a-glance usage totals for the selected agent, keeping prompts,
  // sessions, tokens, and active days out of fine-print notes.
  readonly property var summaryFacts: [
    { key: "todayTokens", label: "Today's tokens" },
    { key: "todayActivity", label: "Today's activity" },
    { key: "allTokens", label: "Total tokens" },
    { key: "allActivity", label: "Total activity" }
  ]
  readonly property var summaryValues: {
    var tTok = Number(usage.todayTokens || 0)
    var tPrm = Number(usage.todayPrompts || 0)
    var tSes = Number(usage.todaySessions || 0)
    var aTok = Number(usage.tokens || 0)
    var aPrm = Number(usage.prompts || 0)
    var aSes = Number(usage.sessions || 0)
    var aDays = Number(usage.activeDays || 0)
    var todayParts = []
    if (tPrm > 0) todayParts.push(tPrm + (tPrm === 1 ? " prompt" : " prompts"))
    if (tSes > 0) todayParts.push(tSes + (tSes === 1 ? " session" : " sessions"))
    var allParts = []
    if (aPrm > 0) allParts.push(aPrm + (aPrm === 1 ? " prompt" : " prompts"))
    if (aDays > 0) allParts.push(aDays + (aDays === 1 ? " day" : " days"))
    else if (aSes > 0) allParts.push(aSes + (aSes === 1 ? " session" : " sessions"))
    return {
      todayTokens: tTok > 0 ? app.formatTokens(tTok) : "\u2014",
      todayActivity: todayParts.length > 0 ? todayParts.join(" · ") : "\u2014",
      allTokens: aTok > 0 ? app.formatTokens(aTok) : "\u2014",
      allActivity: allParts.length > 0 ? allParts.join(" · ") : "\u2014"
    }
  }

  Ui.SettingGroup {
    framed: true
    visible: !searchEmpty && page.currentProvider !== ""
      && (Number(page.usage.tokens || 0) > 0 || Number(page.usage.prompts || 0) > 0
          || Number(page.usage.todayTokens || 0) > 0 || Number(page.usage.todayPrompts || 0) > 0)

    Ui.FactGrid {
      layout: page.summaryFacts
      values: page.summaryValues
    }
  }

  // Prepaid balance or pay-as-you-go spend for API/credit providers.
  Ui.SettingGroup {
    title: page.balance !== null ? "Balance" : "Spend"
    visible: !searchEmpty && (page.balance !== null || page.spend !== null)

    Ui.DataTable {
      columns: [
        { title: "Account", weight: 2 },
        { title: "Status", weight: 2.2 },
        { title: "Amount", weight: 1.4, align: "right" }
      ]
      rows: {
        var out = []
        if (page.balance !== null) {
          var rem = Number(page.balance.remaining || 0)
          var funded = Number(page.balance.funded || 0)
          var cur = page.balance.currency || "USD"
          var ratio = funded > 0 ? Math.max(0, Math.min(1, 1 - rem / funded)) : -1
          out.push({ cells: [
            { text: "Prepaid balance", strong: true },
            ratio >= 0
              ? { text: Math.round(ratio * 100) + " % used", meter: ratio, warn: ratio >= 0.85 || rem <= 0 }
              : { text: rem <= 0 ? "Empty" : "Available" },
            { text: page.formatMoney(rem, cur) + (funded > 0 ? " / " + page.formatMoney(funded, cur) : ""), align: "right" }
          ] })
        }
        if (page.spend !== null && page.balance === null) {
          var amt = Number(page.spend.amount || 0)
          var cap = Number(page.spend.cap || 0)
          var scur = page.spend.currency || "USD"
          var est = page.spend.estimated === true ? "\u2248 " : ""
          var sratio = cap > 0 ? Math.max(0, Math.min(1, amt / cap)) : -1
          out.push({ cells: [
            { text: cap > 0 ? "This month" : "Last 30 days", strong: true },
            sratio >= 0
              ? { text: Math.round(sratio * 100) + " % of cap", meter: sratio, warn: sratio >= 0.85 }
              : { text: page.spend.estimated === true ? "Estimated locally" : "Reported by provider" },
            { text: est + page.formatMoney(amt, scur) + (cap > 0 ? " / " + page.formatMoney(cap, scur) : ""), align: "right" }
          ] })
        }
        return out
      }
    }
  }

  // First among the tables, because limits are the only figures with a
  // deadline attached.
  Ui.SettingGroup {
    title: "Rate limits"
    visible: !searchEmpty && page.limits.length > 0

    Ui.DataTable {
      columns: [
        { title: "Window", weight: 2 },
        { title: "Used", weight: 2.2 },
        { title: "Resets", weight: 1.4, align: "right" }
      ]
      rows: {
        var out = []
        for (var i = 0; i < page.limits.length; i++) {
          var l = page.limits[i]
          out.push({ cells: [
            { text: l.fullLabel || l.label, strong: true },
            { text: l.percent + " %", meter: Number(l.percent) / 100,
              warn: Number(l.percent) >= 80 },
            { text: page.resetWording(l.resetsAt), align: "right" }
          ] })
        }
        return out
      }
    }
  }

  Ui.SettingGroup {
    title: "Accounts"
    visible: !searchEmpty && page.accounts.length > 1

    Ui.DataTable {
      columns: [
        { title: "Account", weight: 1.6 },
        { title: "Plan", weight: 1 },
        { title: "Peak limit", weight: 1.4 },
        { title: "", weight: 0.9, align: "right" }
      ]
      rows: {
        var out = []
        for (var i = 0; i < page.accounts.length; i++) {
          var a = page.accounts[i]
          var pct = a.topPercent !== null && a.topPercent !== undefined ? Number(a.topPercent) : -1
          out.push({ cells: [
            { text: a.label, strong: a.active === true, tag: a.active === true ? "Active" : (a.email || "") },
            { text: a.plan || (a.signedIn === true ? "Signed in" : "Signed out") },
            pct >= 0
              ? { text: pct + " %", meter: pct / 100, warn: pct >= 80 }
              : { text: "\u2014" },
            a.active === true
              ? { text: "" }
              : { action: "Use", id: a.id, actionEnabled: a.signedIn === true }
          ] })
        }
        return out
      }
      onRowAction: function(index, id) {
        page.app.run(["usage", "account-use", page.currentProvider, String(id)])
      }
    }

    Ui.NumberRow {
      label: "Switch threshold"
      description: "Percentage full at which Omarchy offers to switch to another account."
      suffix: "%"
      visible: !searchHidden && page.usage.accountThreshold !== null && page.usage.accountThreshold !== undefined
      from: 50
      to: 100
      step: 5
      value: page.usage.accountThreshold !== null && page.usage.accountThreshold !== undefined
        ? Number(page.usage.accountThreshold) : 95
      onCommitted: function(next) {
        page.app.run(["usage", "account-threshold", page.currentProvider, String(next)])
      }
    }
  }

  // Only drawn when there is at least one non-zero day, so an agent with no
  // daily token history does not spend a full card on seven flat hairlines.
  Ui.SettingGroup {
    title: "Last 7 days"
    visible: !searchEmpty && page.days.length > 0 && page.busiestDay > 0

    Item {
      width: parent.width
      implicitHeight: Style.space(96)
      height: implicitHeight

      Row {
        id: dayBars
        anchors.fill: parent
        spacing: Style.space(8)

        Repeater {
          model: page.days

          Item {
            id: dayBar
            required property var modelData
            required property int index
            width: (dayBars.width - (page.days.length - 1) * dayBars.spacing) / Math.max(1, page.days.length)
            height: dayBars.height

            Text {
              id: figure
              textFormat: Text.PlainText
              anchors.horizontalCenter: parent.horizontalCenter
              anchors.top: parent.top
              text: Number(dayBar.modelData.tokens) > 0 ? page.app.formatTokens(dayBar.modelData.tokens) : ""
              color: Ui.Palette.muted
              font.family: Ui.Palette.fontFamily
              font.pixelSize: Style.font.caption
            }

            Rectangle {
              anchors.bottom: label.top
              anchors.bottomMargin: Style.space(4)
              anchors.horizontalCenter: parent.horizontalCenter
              width: parent.width
              height: {
                var top = page.busiestDay
                var room = parent.height - label.height - figure.height - Style.space(8)
                if (top <= 0) return Style.spacing.hairline
                return Math.max(Style.spacing.hairline, room * Number(dayBar.modelData.tokens) / top)
              }
              radius: Style.space(3)
              color: Ui.Palette.accent
              opacity: dayBar.index === page.days.length - 1 ? 1.0 : 0.72
            }

            Text {
              id: label
              textFormat: Text.PlainText
              anchors.horizontalCenter: parent.horizontalCenter
              anchors.bottom: parent.bottom
              text: Qt.formatDateTime(new Date(dayBar.modelData.date + "T12:00:00"), "ddd")
              color: dayBar.index === page.days.length - 1 ? Ui.Palette.foreground : Ui.Palette.muted
              font.family: Ui.Palette.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
            }
          }
        }
      }
    }
  }

  Ui.SettingGroup {
    title: "By model"
    visible: !searchEmpty && page.models.length > 0

    Ui.DataTable {
      columns: [
        { title: "Model", weight: 2.2 },
        { title: "Input", weight: 0.9, align: "right" },
        { title: "Output", weight: 0.9, align: "right" },
        { title: "Cached", weight: 0.9, align: "right" },
        { title: "Total", weight: 1.0, align: "right" },
        { title: "Share", weight: 1.2 }
      ]
      rows: {
        var out = []
        var busiest = 0
        for (var h = 0; h < page.models.length; h++) busiest = Math.max(busiest, Number(page.models[h].tokens))
        for (var i = 0; i < page.models.length; i++) {
          var m = page.models[i]
          out.push({ cells: [
            { text: m.model, strong: true },
            { text: Number(m.inputTokens || 0) > 0 ? page.app.formatTokens(m.inputTokens) : "\u2014", align: "right" },
            { text: Number(m.outputTokens || 0) > 0 ? page.app.formatTokens(m.outputTokens) : "\u2014", align: "right" },
            { text: Number(m.cacheTokens || 0) > 0 ? page.app.formatTokens(m.cacheTokens) : "\u2014", align: "right" },
            { text: page.app.formatTokens(m.tokens), align: "right" },
            { text: m.share + " %", meter: busiest > 0 ? Number(m.tokens) / busiest : 0 }
          ] })
        }
        return out
      }
    }
  }
}
