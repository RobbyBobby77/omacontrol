pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../ui" as Ui

// The open page: its title and crumb, the page itself in a scrolling
// loader, and the last error under it. Part of SettingsWindow; `app` is
// the window, and the window reaches the loader and the scroll through
// `loader` and `scroll`.
ColumnLayout {
  id: body
  required property var app
  property alias loader: bodyLoader
  property alias scroll: bodyScroll

  Layout.fillWidth: true
  Layout.fillHeight: true
  spacing: 0

  // The page names itself once, here, under the thing it belongs to.
  // The crumb is not decoration: a flat rail of twenty-six rows tells
  // the reader where they can go and nothing about where they are, and
  // this is the line that answers it.
  Item {
    Layout.fillWidth: true
    Layout.preferredHeight: Style.space(64)

    Column {
      anchors.left: parent.left
      anchors.leftMargin: Style.spacing.panelPadding
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width * 0.5
      spacing: Style.space(2)

      // Only where the rail is a grouping rather than a page.
      // "Overview / Overview" and "Network / Network" say nothing
      // twice, and a crumb that is always there stops being read.
      Text {
        textFormat: Text.PlainText
        visible: text !== ""
        text: body.app.pageFor(body.app.pageId).crumb || ""
        color: body.app.muted
        font.family: body.app.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
        // Small caps is what makes it read as a label rather than as
        // a first line of the page.
        font.capitalization: Font.AllUppercase
        font.letterSpacing: Style.space(1)
      }

      Row {
        spacing: Style.space(10)

        // The arrow is the title's, sized with it and on its
        // baseline: a chip here would be a control beside a heading
        // rather than the heading saying where it came from.
        Text {
          textFormat: Text.PlainText
          visible: body.app.pageHeaderBack
          anchors.baseline: pageTitleText.baseline
          text: "\u2039"
          color: body.app.muted
          font.family: body.app.fontFamily
          font.pixelSize: Style.font.display
          font.bold: true

          MouseArea {
            anchors.fill: parent
            anchors.margins: -Style.space(6)
            cursorShape: Qt.PointingHandCursor
            onClicked: body.app.pageHeaderBackTriggered()
          }
        }

        Text {
          id: pageTitleText
          textFormat: Text.PlainText
          text: body.app.pageHeaderTitle
          color: body.app.foreground
          font.family: body.app.fontFamily
          font.pixelSize: Style.font.display
          font.bold: true
        }

        // On the title's baseline rather than centred on it: two
        // sizes centred against each other read as two things, and
        // this is the page said once and then qualified.
        Text {
          textFormat: Text.PlainText
          anchors.baseline: pageTitleText.baseline
          visible: body.app.pageHeaderNote !== ""
          text: body.app.pageHeaderNote
          color: body.app.muted
          font.family: body.app.fontFamily
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }
    }

    Row {
      anchors.right: parent.right
      anchors.rightMargin: Style.spacing.panelPadding
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(9)

      // A control that governs the whole page belongs beside the page
      // name rather than repeated as the first row of the body.
      Loader {
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: bodyLoader.item && bodyLoader.item.headerControl
          ? bodyLoader.item.headerControl : null
      }

    }
  }

  Rectangle {
    Layout.fillWidth: true
    Layout.preferredHeight: Style.spacing.hairline
    color: body.app.hairline
  }

  // The clip runs a gutter outside the page, and the page sits back
  // in by the same gutter, so nothing moves on screen. A row's cursor
  // band reaches into the margin to give its text room, and clipped at
  // the page edge it was cut back to flush with the words.
  Flickable {
    id: bodyScroll
    readonly property real gutter: Math.min(Style.space(10), Style.spacing.panelPadding)
    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.margins: Style.spacing.panelPadding - gutter
    clip: true
    contentWidth: width
    contentHeight: bodyLoader.implicitHeight + gutter * 2
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick

    Loader {
      id: bodyLoader
      x: bodyScroll.gutter
      y: bodyScroll.gutter
      width: bodyScroll.width - bodyScroll.gutter * 2
      // setSource passes `app` in as an initial property, so a page's
      // bindings never evaluate against a null window.
      Component.onCompleted: setSource(body.app.sectionSource(body.app.pageId), { app: body.app })
    }
  }

  Text {
    textFormat: Text.PlainText
    Layout.fillWidth: true
    Layout.margins: Style.spacing.panelPadding
    Layout.topMargin: 0
    visible: body.app.lastError !== ""
    text: body.app.lastError
    color: Ui.Palette.urgent
    wrapMode: Text.WordWrap
    font.family: body.app.fontFamily
    font.pixelSize: Style.font.caption
  }
}
