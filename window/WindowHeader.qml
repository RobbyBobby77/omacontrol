pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../ui" as Ui

// The strip across the top of the window: its name and version, whether
// it is behind, what it has changed and the way to undo that. Part of
// SettingsWindow; `app` is the window, as it is for the pages.
Rectangle {
  id: header
  required property var app
  signal undoAllRequested()

  Layout.fillWidth: true
  implicitHeight: Style.spacing.controlHeight + Style.space(8)
  color: header.app.chrome

  Row {
    anchors.left: parent.left
    anchors.leftMargin: Style.spacing.panelPadding
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(8)

    Text {
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      text: "OmaControl"
      color: header.app.foreground
      font.family: header.app.fontFamily
      font.pixelSize: Style.font.title
      font.bold: true
    }

    // A number in the name's own weight would be read as part of it.
    Text {
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      visible: header.app.selfVersion !== ""
      text: header.app.selfVersion
      color: header.app.muted
      font.family: header.app.fontFamily
      font.pixelSize: Style.font.caption
    }
  }

  Row {
    anchors.right: parent.right
    anchors.rightMargin: Style.spacing.panelPadding
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(8)

    // Beside the count rather than at the foot of the sidebar: being
    // behind is a fact about the window, like what it has changed, and
    // the foot of a long menu is the last place anyone reads.
    Text {
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      visible: !header.app.busy && header.app.loaded && header.app.selfBehind > 0
      text: "\uf0e7  Update available ("
        + (header.app.selfBehind === 1 ? "1 commit behind" : header.app.selfBehind + " commits behind") + ")"
      color: header.app.accent
      font.family: header.app.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
      font.underline: updateMouse.containsMouse
      rightPadding: Style.space(8)

      MouseArea {
        id: updateMouse
        anchors.fill: parent
        anchors.margins: -Style.space(4)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (header.app.selfId !== "") header.app.run(["plugin", "update", header.app.selfId])
      }
    }

    // What has changed is a fact about the window, not about the page
    // on screen — the live pages change nothing this window tracks, and
    // a count beside their name read as though it were about them. So
    // the count and what undoes it sit here, together, once.
    Text {
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      visible: header.app.changedLabel !== ""
      text: header.app.changedLabel
      color: header.app.muted
      font.family: header.app.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    Ui.Chip {
      anchors.verticalCenter: parent.verticalCenter
      visible: header.app.changedSettings.length > 0
      text: "Undo all"
      onClicked: header.undoAllRequested()
    }

    Ui.KeyCap {
      anchors.verticalCenter: parent.verticalCenter
      key: "esc"
    }
  }
}
