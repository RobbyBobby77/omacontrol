pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../ui" as Ui

// The keys that apply here, across the foot of the window, and what is
// happening right now at the far end. Part of SettingsWindow; `app` is
// the window.
Rectangle {
  id: keyHints
  required property var app

  Layout.fillWidth: true
  implicitHeight: Style.spacing.controlHeight + Style.space(4)
  color: keyHints.app.chrome

  Row {
    anchors.left: parent.left
    anchors.leftMargin: Style.spacing.panelPadding
    anchors.verticalCenter: parent.verticalCenter
    // Wide enough between entries that each key and what it does read as
    // one thing, rather than the whole bar reading as one long line.
    spacing: Style.space(18)

    Repeater {
      model: keyHints.app.navLegend

      delegate: Row {
        id: legendKey
        required property var modelData
        spacing: Style.space(5)

        // A hint can answer to more than one key — the arrows, or Alt
        // and an arrow — and a cap per key is what says they are
        // pressed together rather than one key called "alt ↑".
        Repeater {
          model: legendKey.modelData.keys

          delegate: Ui.KeyCap {
            required property var modelData
            anchors.verticalCenter: parent.verticalCenter
            key: modelData
          }
        }

        Text {
          textFormat: Text.PlainText
          anchors.verticalCenter: parent.verticalCenter
          text: legendKey.modelData.label
          color: keyHints.app.muted
          font.family: keyHints.app.fontFamily
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }
    }
  }

  Text {
    textFormat: Text.PlainText
    anchors.right: parent.right
    anchors.rightMargin: Style.spacing.panelPadding
    anchors.verticalCenter: parent.verticalCenter
    visible: keyHints.app.statusNote !== ""
    text: keyHints.app.statusNote
    color: keyHints.app.muted
    font.family: keyHints.app.fontFamily
    font.pixelSize: Style.font.caption
    font.bold: true
  }
}
