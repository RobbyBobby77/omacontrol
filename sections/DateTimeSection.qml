import QtQuick
import "../ui" as Ui

// Injected by the window when the page is loaded: the state every
// row reads, and the calls every control makes.
Ui.SectionBody {
  id: page
  property var app: null

  readonly property var languages: app.datetime.languages !== undefined ? app.datetime.languages : []
  readonly property var formatOptions: app.datetime.formatOptions !== undefined ? app.datetime.formatOptions : []
  readonly property string currentRegion: app.datetime.region !== undefined ? String(app.datetime.region) : ""

  Ui.SettingGroup {
    title: "Clock"

    Ui.ActionRow {
      label: "Timezone"
      description: page.app.datetime.timezone ? String(page.app.datetime.timezone) : "Unknown"
      buttonText: "Change…"
      onTriggered: {
        page.app.hide()
        page.app.run(["menu", "run", "setup.region.timezone"])
      }
    }

    Ui.ActionRow {
      label: "System time"
      description: (page.app.datetime.now ? String(page.app.datetime.now) : "")
        + (page.app.datetime.ntp === true
           ? (page.app.datetime.synchronized === true ? " · synchronized" : " · syncing")
           : " · automatic sync off")
      buttonText: "Resync…"
      onTriggered: {
        page.app.hide()
        page.app.run(["menu", "run", "update.time"])
      }
    }
  }

  Ui.SettingGroup {
    title: "Region and language"
    visible: !searchEmpty && (page.languages.length > 0 || page.formatOptions.length > 0 || page.currentRegion !== "")

    Ui.PickerRow {
      label: "Language"
      description: "Changes the Omarchy shell immediately; apps follow on next launch."
      visible: !searchHidden && page.languages.length > 0
      searchable: true
      value: page.app.datetime.language !== undefined ? String(page.app.datetime.language) : ""
      options: page.languages
      onPicked: function(next) { page.app.set("language", next) }
      changed: page.app.isChanged("language")
      onResetRequested: page.app.resetSetting("language")
    }

    Ui.PickerRow {
      label: "Date and number formats"
      description: "How dates, times, numbers and units are written."
      visible: !searchHidden && page.formatOptions.length > 0
      searchable: true
      value: page.app.datetime.formats !== undefined ? String(page.app.datetime.formats) : "default"
      options: page.formatOptions
      onPicked: function(next) { page.app.set("region-formats", next) }
      changed: page.app.isChanged("region-formats")
      onResetRequested: page.app.resetSetting("region-formats")
    }

    Ui.ChoiceRow {
      label: "Edition"
      description: "China or global apps, hotkeys and mirrors."
      visible: !searchHidden && page.currentRegion !== ""
      value: page.currentRegion
      options: [
        { value: "global", label: "Global" },
        { value: "cn", label: "China" }
      ]
      onPicked: function(next) {
        if (next === page.currentRegion) return
        page.app.hide()
        page.app.run(["menu", "run", "setup.region.edition." + next])
      }
    }
  }
}
