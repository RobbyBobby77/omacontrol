pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui
import "../ui" as Ui

// Injected by the window when the page is loaded: the state every
// row reads, and the calls every control makes.
Ui.SectionBody {
  id: page
  property var app: null

  readonly property var layout: (app.barState.layout !== undefined ? app.barState.layout : ({}))
  readonly property var dockPinned: (app.dockState.pinned !== undefined ? app.dockState.pinned : [])

  function widgets(section) {
    var list = layout[section]
    return list !== undefined && list !== null ? list : []
  }

  // Widths, in step with the ids above: a spacer is nothing but its width, so
  // its row cannot describe itself without this. Null everywhere else.
  readonly property var layoutSizes: (app.barState.sizes !== undefined ? app.barState.sizes : ({}))
  function sizeAt(section, index) {
    var list = layoutSizes[section]
    var size = list !== undefined && list !== null ? list[index] : null
    return size === undefined || size === null ? -1 : Number(size)
  }

  // Blank space is the one bar widget you add rather than own — its manifest
  // allows more than one — so it is added to a section here and removed from
  // it, and never sits in the Disabled group waiting to come back.
  readonly property string spacerId: "omarchy.spacer"

  // One width for every row's controls, so the names after them line up down
  // the whole page. Wide enough for the longest set — two arrows, Move and
  // Disable — since a row that outgrew it would push its own name out of the
  // column and undo the point of having one, and no wider than that: the
  // slack is space between a widget and its own controls.
  readonly property real controlsWidth: Style.space(200)

  // The bar's sections in the order Omarchy draws them (4.5+). centerBegin and
  // centerEnd hang off either edge of the centred group; tray lives inside the
  // tray widget's drawer.
  readonly property var sections: [
    { key: "left", title: "Left" },
    { key: "centerBegin", title: "Center begin" },
    { key: "center", title: "Center" },
    { key: "centerEnd", title: "Center end" },
    { key: "right", title: "Right" },
    { key: "tray", title: "Tray" }
  ]
  readonly property var sectionKeys: sections.map(function(s) { return s.key })
  function sectionTitle(key) {
    for (var i = 0; i < sections.length; i++)
      if (sections[i].key === key) return sections[i].title
    return key
  }

  // The bar stores ids; the plugin list is where the names are.
  function widgetName(id) {
    var list = app.plugins
    for (var i = 0; i < list.length; i++)
      if (list[i].id === id) return list[i].name
    return id
  }

  Ui.SettingGroup {
    title: "Placement"

    Ui.PickerRow {
      label: "Position"
      value: page.app.barState.position !== undefined ? String(page.app.barState.position) : "top"
      options: ["top", "bottom", "left", "right"]
      onPicked: function(next) { page.app.set("bar-position", next) }
      changed: page.app.isChanged("bar-position")
      onResetRequested: page.app.resetSetting("bar-position")
    }

    Ui.PickerRow {
      label: "Background"
      description: "Glassy blurs what is behind the bar; clear lets the wallpaper show through."
      value: page.app.barState.background !== undefined ? String(page.app.barState.background) : "none"
      // Named as Omarchy's own menu names them; none is what it stores for clear.
      options: [
        { value: "opaque", label: "Opaque" },
        { value: "glassy", label: "Glassy" },
        { value: "none", label: "Clear" }
      ]
      onPicked: function(next) { page.app.set("bar-background", next) }
      changed: page.app.isChanged("bar-background")
      onResetRequested: page.app.resetSetting("bar-background")
    }

    Ui.PickerRow {
      label: "Clock format"
      visible: !searchHidden && page.app.barState.hasClock === true
      value: page.app.barState.clockFormat !== undefined ? String(page.app.barState.clockFormat) : "dddd HH:mm"
      options: [
        { value: "dddd HH:mm", label: "Sunday 14:30" },
        { value: "dddd h:mm AP", label: "Sunday 2:30 PM" },
        { value: "dddd HH:mm:ss", label: "Sunday 14:30:05" },
        { value: "dddd h:mm:ss AP", label: "Sunday 2:30:05 PM" },
        { value: "HH:mm", label: "14:30" },
        { value: "h:mm AP", label: "2:30 PM" },
        { value: "ddd d MMM HH:mm", label: "Sun 3 May 14:30" },
        { value: "ddd d MMM h:mm AP", label: "Sun 3 May 2:30 PM" },
        { value: "d MMMM 'W'ww yyyy", label: "3 May W18 2026" },
        { value: "yyyy-MM-dd HH:mm", label: "2026-05-03 14:30" }
      ]
      onPicked: function(next) { page.app.set("bar-clock-format", next) }
      changed: page.app.isChanged("bar-clock-format")
      onResetRequested: page.app.resetSetting("bar-clock-format")
    }

    Ui.SwitchRow {
      label: "Battery percentage"
      description: "Shows the charge percentage beside the battery icon in the bar."
      visible: !searchHidden && page.app.barState.hasPower === true && page.app.power.hasBattery === true
      checked: page.app.barState.batteryPercent === true
      onRequested: function(next) { page.app.set("bar-battery-percent", next ? "true" : "false") }
      changed: page.app.isChanged("bar-battery-percent")
      onResetRequested: page.app.resetSetting("bar-battery-percent")
    }
  }

  Ui.SettingGroup {
    title: "Dock"

    Ui.PickerRow {
      label: "Position"
      value: page.app.dockState.position !== undefined ? String(page.app.dockState.position) : "bottom"
      options: ["top", "bottom", "left", "right"]
      onPicked: function(next) { page.app.set("dock-position", next) }
      changed: page.app.isChanged("dock-position")
      onResetRequested: page.app.resetSetting("dock-position")
    }

    Ui.PickerRow {
      label: "Visibility"
      description: "Whether the dock stays out, hides once a window opens, or waits at the screen edge."
      value: page.app.dockState.visibility !== undefined ? String(page.app.dockState.visibility) : "first-app"
      options: [
        { value: "always", label: "Always" },
        { value: "first-app", label: "Hide on app" },
        { value: "hidden", label: "Auto-hide" },
        { value: "off", label: "Off" }
      ]
      onPicked: function(next) { page.app.set("dock-visibility", next) }
      changed: page.app.isChanged("dock-visibility")
      onResetRequested: page.app.resetSetting("dock-visibility")
    }

    Ui.PickerRow {
      label: "Background"
      description: "Auto stands the icons on a glassy shelf once a window opens; clear leaves them bare."
      value: page.app.dockState.background !== undefined ? String(page.app.dockState.background) : "auto"
      options: [
        { value: "auto", label: "Auto" },
        { value: "glassy", label: "Glassy" },
        { value: "none", label: "Clear" }
      ]
      onPicked: function(next) { page.app.set("dock-background", next) }
      changed: page.app.isChanged("dock-background")
      onResetRequested: page.app.resetSetting("dock-background")
    }
  }

  Ui.SettingGroup {
    title: "Pinned in dock"
    note: page.dockPinned.length === 0
      ? "No apps pinned. Pin any app from the Apps page."
      : "Order shown on the dock. Pin more from the Apps page."

    Repeater {
      model: page.dockPinned

      delegate: Ui.SettingRow {
        id: pinRow
        required property var modelData
        required property int index
        readonly property int total: page.dockPinned.length

        width: parent.width
        label: String(modelData)
        leadingWidth: page.controlsWidth
        leading: Row {
          spacing: Style.space(6)

          Button {
            anchors.verticalCenter: parent.verticalCenter
            enabled: pinRow.index > 0
            opacity: enabled ? 1 : 0.35
            text: "\uf062"
            bordered: true
            foreground: Ui.Palette.foreground
            accent: Ui.Palette.accent
            fontFamily: Ui.Palette.fontFamily
            fontSize: Style.font.caption
            onClicked: page.app.run(["dock", "shift", String(pinRow.index), "up"])
          }

          Button {
            anchors.verticalCenter: parent.verticalCenter
            enabled: pinRow.index < pinRow.total - 1
            opacity: enabled ? 1 : 0.35
            text: "\uf063"
            bordered: true
            foreground: Ui.Palette.foreground
            accent: Ui.Palette.accent
            fontFamily: Ui.Palette.fontFamily
            fontSize: Style.font.caption
            onClicked: page.app.run(["dock", "shift", String(pinRow.index), "down"])
          }

          Button {
            anchors.verticalCenter: parent.verticalCenter
            text: "Unpin"
            bordered: true
            foreground: Ui.Palette.foreground
            accent: Ui.Palette.accent
            fontFamily: Ui.Palette.fontFamily
            fontSize: Style.font.caption
            onClicked: page.app.run(["dock", "unpin", String(pinRow.modelData)])
          }
        }
      }
    }

    Ui.ActionRow {
      label: "Default dock pins"
      description: "Restores Omarchy's default dock settings and pinned apps."
      buttonText: "Restore defaults"
      onTriggered: page.app.run(["dock", "defaults"])
    }
  }

  // Every bar widget appears once on this page: under the section it sits in,
  // or — if it is disabled — in the group at the foot. A list of switches
  // beside the three section lists would have named each widget twice and left
  // the reader to work out which of the two lists to believe.
  readonly property var barWidgets: {
    var all = app.plugins !== undefined ? app.plugins : []
    var out = []
    for (var i = 0; i < all.length; i++)
      if ((all[i].kinds || []).indexOf("bar-widget") !== -1) out.push(all[i])
    return out
  }

  function inBar(id) {
    var keys = sectionKeys
    for (var s = 0; s < keys.length; s++) {
      var list = widgets(keys[s])
      for (var i = 0; i < list.length; i++)
        if (String(list[i]) === String(id)) return true
    }
    return false
  }

  readonly property var offWidgets: barWidgets.filter(function(widget) {
    return widget.id !== page.spacerId && !page.inBar(widget.id)
  }).sort(function(a, b) { return String(a.name).localeCompare(String(b.name)) })

  // ---------------- layout -------------------------------------------------
  // One group per section, in the order the bar draws them. A widget moves
  // sideways between sections and up or down within one, which is the whole
  // vocabulary the bar has: there is no position beyond which section and
  // which place in it.
  Repeater {
    model: page.sections

    delegate: Ui.SettingGroup {
      id: sectionGroup
      required property var modelData
      readonly property string sectionKey: modelData.key
      width: parent.width
      title: modelData.title
      note: page.widgets(modelData.key).length === 0 ? "Nothing here yet." : ""

      Repeater {
        model: page.widgets(sectionGroup.modelData.key)
        delegate: Ui.SettingRow {
          id: widgetRow
          required property var modelData
          required property int index
          readonly property string section: sectionGroup.sectionKey
          readonly property int total: page.widgets(section).length

          readonly property bool isSpacer: String(modelData) === page.spacerId

          // A width takes a state refresh to come back, so two presses inside
          // that window would both compute from the same stale number and the
          // second would be swallowed. What was asked for stands until the
          // answer arrives.
          readonly property int size: page.sizeAt(section, index)
          property int pending: -1
          readonly property int effective: pending >= 0 ? pending : size
          onSizeChanged: if (size === pending) pending = -1

          function setSize(next) {
            var wanted = Math.max(0, Math.min(400, next))
            if (wanted === effective) return
            pending = wanted
            page.app.run(["bar", "spacer", "size", section, String(index), String(wanted)])
          }

          width: parent.width
          label: isSpacer ? "Spacer" : page.widgetName(modelData)
          // The width was the description while there was nowhere else to
          // say it. The slider reads it out now, so the row says what every
          // other row in the list says: which widget this is.
          description: modelData

          // The width is the only thing a spacer has, so the cursor edits it
          // directly rather than making the reader reach for the buttons.
          navKeys: isSpacer ? [{ key: "←→", label: "Width" }] : []
          onNavStep: function(delta) {
            if (widgetRow.isSpacer) widgetRow.setSize(widgetRow.effective + delta * 4)
          }

          // Which section a widget belongs to is one decision, so it is one
          // button: Move asks, and the sections it is not in answer.
          property bool choosing: false
          readonly property var elsewhere: page.sectionKeys.filter(function(s) {
            return s !== widgetRow.section
          })

          // Everything you can do to a row sits in front of its name, in the
          // order you reach for it: where it sits, then which section, then
          // whether it is in the bar at all. One width for the lot, so every
          // name in the list starts in the same place.
          leadingWidth: page.controlsWidth
          leading: Row {
            spacing: Style.space(6)

            // Its place within the section is a straight nudge.
            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: !widgetRow.choosing
              enabled: widgetRow.index > 0
              opacity: enabled ? 1 : 0.35
              text: "\uf062"
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: page.app.run(["bar", "shift-at", widgetRow.section, String(widgetRow.index),
                                       "up", String(widgetRow.modelData)])
            }

            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: !widgetRow.choosing
              enabled: widgetRow.index < widgetRow.total - 1
              opacity: enabled ? 1 : 0.35
              text: "\uf063"
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: page.app.run(["bar", "shift-at", widgetRow.section, String(widgetRow.index),
                                       "down", String(widgetRow.modelData)])
            }

            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: !widgetRow.choosing
              text: "Move"
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: widgetRow.choosing = true
            }

            // Which section a widget belongs to is one decision, so it is one
            // button: Move asks, and the sections it is not in answer.
            Repeater {
              model: widgetRow.choosing ? widgetRow.elsewhere : []
              delegate: Button {
                required property var modelData
                anchors.verticalCenter: parent.verticalCenter
                text: page.sectionTitle(modelData)
                bordered: true
                foreground: Ui.Palette.foreground
                accent: Ui.Palette.accent
                fontFamily: Ui.Palette.fontFamily
                fontSize: Style.font.caption
                // The move goes first and the buttons close after it. Closing
                // them empties this Repeater's model, which destroys this
                // delegate and invalidates the context every id in here is
                // resolved through — `page` included, so the line that did the
                // work came after the line that took away its ability to do it,
                // and the move was silently dropped.
                //
                // By place, not by id: two spacers in a section are the same
                // id twice, and only where they sit tells them apart. The id
                // rides along to be checked against the slot.
                onClicked: {
                  page.app.run(["bar", "move-at", widgetRow.section, String(widgetRow.index),
                                modelData, String(widgetRow.modelData)])
                  widgetRow.choosing = false
                }
              }
            }

            // Asking and then thinking better of it has to be possible.
            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: widgetRow.choosing
              text: "\uf00d"
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: widgetRow.choosing = false
            }

            // A spacer is removed rather than disabled: there is nothing of it
            // to keep, and nothing waiting in the Disabled group to come back.
            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: widgetRow.isSpacer && !widgetRow.choosing
              text: "Remove"
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: page.app.run(["bar", "spacer", "remove", widgetRow.section, String(widgetRow.index)])
            }

            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: !widgetRow.isSpacer && !widgetRow.choosing
              text: "Disable"
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: page.app.run(["bar", "disable", String(widgetRow.modelData)])
            }
          }

          // The width is read and set the way every other number in this
          // window is: the slider fills the control side of the row and says
          // what it is worth beside it, the same shape NumberRow gives a
          // setting on any other page. It is a value, not something you do to
          // the row, so it stays on the right while the controls lead.
          Row {
            width: parent.width
            visible: widgetRow.isSpacer && !widgetRow.choosing
            spacing: Style.space(10)

            // Written when the drag ends, like every other slider here, so
            // crossing the row is one write rather than a hundred.
            PanelSlider {
              id: widthSlider
              width: parent.width - widthReadout.width - Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              integer: true
              step: 2
              minimum: 0
              maximum: 400
              value: widgetRow.effective
              onReleased: function(next) { widgetRow.setSize(next) }
            }

            Text {
              id: widthReadout
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(76)
              horizontalAlignment: Text.AlignRight
              text: (widthSlider.dragging ? Math.round(widthSlider.liveValue) : widgetRow.effective) + " px"
              color: Ui.Palette.muted
              font.family: Ui.Palette.fontFamily
              font.pixelSize: Style.font.caption
            }
          }
        }
      }

    }
  }

  // One row rather than one under each section: three of these said the same
  // thing three times, and where a spacer goes is a question the row can ask
  // once it is pressed — the same way Move asks it.
  Ui.SettingGroup {
    Ui.SettingRow {
      id: addSpacer
      width: parent.width
      label: "Add spacer"
      description: "Blank space, as wide as you set it. Add as many as you like."
      // The same column as the rows above, so this name lines up with theirs.
      leadingWidth: page.controlsWidth

      property bool choosing: false
      navKeys: [{ key: "↵", label: "Add" }]
      onNavActivate: addSpacer.choosing = true

      // Everything you can do sits in front of the name here too, so this row
      // reads like the ones above it: press Add, then say where.
      leading: Row {
        spacing: Style.space(6)

        Button {
          anchors.verticalCenter: parent.verticalCenter
          visible: !addSpacer.choosing
          text: "Add"
          bordered: true
          foreground: Ui.Palette.foreground
          accent: Ui.Palette.accent
          fontFamily: Ui.Palette.fontFamily
          fontSize: Style.font.caption
          onClicked: addSpacer.choosing = true
        }

        Repeater {
          model: addSpacer.choosing ? page.sectionKeys : []
          delegate: Button {
            required property var modelData
            anchors.verticalCenter: parent.verticalCenter
            text: page.sectionTitle(modelData)
            bordered: true
            foreground: Ui.Palette.foreground
            accent: Ui.Palette.accent
            fontFamily: Ui.Palette.fontFamily
            fontSize: Style.font.caption
            // The work first: closing the buttons destroys this delegate along
            // with the context every id here resolves through.
            onClicked: {
              page.app.run(["bar", "spacer", "add", modelData])
              addSpacer.choosing = false
            }
          }
        }

        Button {
          anchors.verticalCenter: parent.verticalCenter
          visible: addSpacer.choosing
          text: "\uf00d"
          bordered: true
          foreground: Ui.Palette.foreground
          accent: Ui.Palette.accent
          fontFamily: Ui.Palette.fontFamily
          fontSize: Style.font.caption
          onClicked: addSpacer.choosing = false
        }
      }
    }
  }

  // Not settings, but the other half of the layout: what the bar could show
  // and does not.
  Ui.SettingGroup {
    rowSpacing: Style.space(2)
    title: "Disabled"
    note: page.offWidgets.length === 0
      ? "Every widget you have is in the bar."
      : "These keep their settings and their old place until they are enabled again."

    Repeater {
      model: page.offWidgets

      delegate: Ui.WidgetRow {
        required property var modelData
        width: parent.width
        buttonText: "Enable"
        label: String(modelData.name)
        detail: String(modelData.id)
        onTriggered: page.app.run(["bar", "enable", String(modelData.id)])
      }
    }
  }
}
