pragma ComponentBehavior: Bound
import QtQuick
import "../ui" as Ui

// Every option Hyprland describes, for the ones no other page covers. Hyprland
// is the catalogue: the names, ranges and choices come from it, so a new
// Hyprland brings its new options here without a line changing.
//
// Three hundred and fifty rows at once is a window that thinks about every
// keypress, so it shows one section at a time, or what the box finds across
// all of them.
Ui.SectionBody {
  id: page
  property var app: null

  Component.onCompleted: page.app.pollOptions()

  readonly property var all: page.app.hyprOptions
  property string section: "general"
  property string query: ""
  property bool onlyChanged: false
  readonly property int cap: 60

  readonly property var sections: {
    var seen = {}, out = []
    for (var i = 0; i < page.all.length; i++) {
      var s = page.all[i].section
      if (!seen[s]) { seen[s] = true; out.push(s) }
    }
    return out.sort()
  }

  function keyOf(option) { return option.page ? option.page : "opt:" + option.name }

  readonly property var matching: {
    var q = page.query.trim().toLowerCase()
    var out = []
    for (var i = 0; i < page.all.length; i++) {
      var o = page.all[i]
      if (page.onlyChanged && !page.app.isChanged(page.keyOf(o))) continue
      if (q !== "") {
        if (o.name.toLowerCase().indexOf(q) === -1 && o.description.toLowerCase().indexOf(q) === -1) continue
      } else if (!page.onlyChanged && o.section !== page.section) continue
      out.push(o)
    }
    return out
  }
  readonly property var shown: page.matching.slice(0, page.cap)

  Ui.SettingGroup {
    Ui.TextRow {
      label: "Find an option"
      placeholder: "tearing, vrr, cursor…"
      value: page.query
      onCurrentTextChanged: page.query = currentText
      onCommitted: function(next) { page.query = next }
    }

    Ui.PickerRow {
      label: "Section"
      visible: !searchHidden && page.query.trim() === "" && !page.onlyChanged
      options: page.sections
      value: page.section
      onPicked: function(next) { page.section = next }
    }

    Ui.SwitchRow {
      label: "Only what I've changed"
      checked: page.onlyChanged
      onRequested: function(next) { page.onlyChanged = next }
    }
  }

  Ui.SettingGroup {
    id: list
    title: page.query.trim() !== "" || page.onlyChanged
      ? (page.matching.length === 1 ? "1 option" : page.matching.length + " options")
      : page.section
    note: page.all.length === 0 ? "Asking Hyprland…"
      : page.matching.length > page.cap
        ? "Showing the first " + page.cap + ". Type more to narrow it down." : ""

    // A count, not the list: every write re-reads the options, and a new list
    // rebuilt every row — the cursor lost its row, so the Backspace that
    // should reset the setting just changed reset nothing. With a count the
    // rows are slots that stay, and only what is in them moves.
    Repeater {
      model: page.shown.length

      delegate: Loader {
        id: slot
        required property int index
        readonly property var modelData: page.shown[slot.index]
          || ({ name: "", description: "", kind: "string", min: null, max: null, choices: [], value: "" })
        readonly property string key: page.keyOf(slot.modelData)
        readonly property string label: slot.modelData.name.indexOf(":") !== -1
          ? slot.modelData.name.substring(slot.modelData.name.indexOf(":") + 1) : slot.modelData.name
        readonly property string description: {
          var d = String(slot.modelData.description || "")
          return d.length > 0 ? d.charAt(0).toUpperCase() + d.substring(1) : ""
        }
        readonly property bool bounded: slot.modelData.min !== null && slot.modelData.max !== null
          && slot.modelData.max - slot.modelData.min <= 2000
        function write(value) { page.app.setHypr("opt:" + slot.modelData.name, String(value)) }

        width: list.width
        sourceComponent: slot.modelData.kind === "bool" ? switchRow
          : slot.modelData.kind === "enum" ? choiceRow
          : slot.modelData.kind === "int" && slot.bounded ? numberRow
          : textRow

        Component {
          id: switchRow
          Ui.SwitchRow {
            label: slot.label
            description: slot.description
            checked: slot.modelData.value === true
            onRequested: function(next) { slot.write(next) }
            changed: page.app.isChanged(slot.key)
            onResetRequested: page.app.resetSetting(slot.key)
          }
        }

        Component {
          id: choiceRow
          Ui.PickerRow {
            label: slot.label
            description: slot.description
            options: slot.modelData.choices.map(function(c) { return { value: String(c.value), label: c.label } })
            value: String(slot.modelData.value)
            onPicked: function(next) { slot.write(next) }
            changed: page.app.isChanged(slot.key)
            onResetRequested: page.app.resetSetting(slot.key)
          }
        }

        Component {
          id: numberRow
          Ui.NumberRow {
            label: slot.label
            description: slot.description
            value: Number(slot.modelData.value)
            from: slot.modelData.min
            to: slot.modelData.max
            onCommitted: function(next) { slot.write(next) }
            changed: page.app.isChanged(slot.key)
            onResetRequested: page.app.resetSetting(slot.key)
          }
        }

        Component {
          id: textRow
          Ui.TextRow {
            label: slot.label
            description: slot.description
            value: String(slot.modelData.value)
            placeholder: ({
              color: "rgba(33ccffee)",
              gradient: "rgba(33ccffee) rgba(00ff99ee) 45deg",
              gap: "5, or 5 10 5 10",
              vec2: "x y",
              float: "a number",
              int: "a whole number"
            })[slot.modelData.kind] || ""
            onCommitted: function(next) { if (next !== String(slot.modelData.value)) slot.write(next) }
            changed: page.app.isChanged(slot.key)
            onResetRequested: page.app.resetSetting(slot.key)
          }
        }
      }
    }
  }
}
