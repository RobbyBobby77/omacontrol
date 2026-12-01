pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui
import "../ui" as Ui

// The one-column menu down the left: the search box, then every page in
// its block. Part of SettingsWindow; `app` is the window.
Rectangle {
  id: sidebar
  required property var app
  property alias searchField: searchField

  Layout.fillHeight: true
  Layout.preferredWidth: Style.space(262)
  color: sidebar.app.surface

  ColumnLayout {
    anchors.fill: parent
    anchors.topMargin: Style.space(12)
    anchors.leftMargin: Style.space(10)
    anchors.rightMargin: Style.space(10)
    anchors.bottomMargin: Style.space(14)
    spacing: Style.space(10)

    // At the top of the column it filters. It lived in the window
    // header on the argument that a search crosses every rail — but
    // the rail is gone, and what a search now narrows is this one
    // sidebar, item by item, in front of you.
    Item {
      Layout.fillWidth: true
      Layout.preferredHeight: searchField.implicitHeight

      Text {
        id: searchGlyph
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.leftMargin: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        text: "\uf002"
        color: sidebar.app.muted
        font.family: sidebar.app.fontFamily
        font.pixelSize: Style.font.iconSmall
        z: 1
      }

      // Built only while the window is shown. A live text field reads
      // the clipboard whenever another application changes it, with no
      // size limit and no deadline, so a hidden window that kept one
      // would let any application stall the whole shell without a
      // paste. The query outlives the field, so reopening still shows
      // the last search.
      Loader {
        id: searchField
        anchors.fill: parent
        active: sidebar.app.shown
        sourceComponent: searchFieldComponent
      }

      Component {
        id: searchFieldComponent

        TextField {
          Component.onCompleted: text = sidebar.app.searchQuery
          // The kit's own knob, not an override of the `leftPadding` it
          // derives from it — that binding also carries the border
          // inset, and replacing it means re-deriving something the kit
          // already gets right.
          horizontalPadding: Style.space(26)
          placeholderText: "Search settings"
          foreground: sidebar.app.foreground
          accent: sidebar.app.accent
          font.family: sidebar.app.fontFamily
          onTextChanged: sidebar.app.searchQuery = text
          // Escape gives the keyboard back to the page rather than
          // closing the window out from under a search.
          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
              if (text !== "") text = ""
              sidebar.app.navTakeFocus()
              event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                       || event.key === Qt.Key_Down) {
              sidebar.app.navTakeFocus()
              sidebar.app.navMove(1)
              event.accepted = true
            }
          }
        }
      }
    }

    Flickable {
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      contentWidth: width
      contentHeight: sidebarColumn.implicitHeight
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: sidebarColumn
        width: parent.width
        spacing: Style.space(11)

        Repeater {
          model: sidebar.app.sidebarBlocks

          delegate: Column {
            id: block
            required property var modelData
            required property int index
            width: sidebarColumn.width
            spacing: Style.space(2)

            Text {
              textFormat: Text.PlainText
              visible: block.modelData.title !== ""
              leftPadding: Style.space(11)
              bottomPadding: Style.space(2)
              text: block.modelData.title
              color: sidebar.app.muted
              font.family: sidebar.app.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.capitalization: Font.AllUppercase
              font.letterSpacing: Style.space(1)
            }

            Repeater {
              model: block.modelData.items

              delegate: Column {
                id: entry
                required property var modelData
                readonly property bool current: modelData.id === sidebar.app.openItem.id
                width: parent.width
                spacing: Style.space(1)

                Rectangle {
                  width: parent.width
                  implicitHeight: Style.spacing.controlHeight + Style.space(4)
                  radius: Style.cornerRadius
                  color: entry.current ? sidebar.app.accent
                    : (itemMouse.containsMouse ? Ui.Palette.hover : "transparent")

                  MouseArea {
                    id: itemMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sidebar.app.pickItem(entry.modelData.id)
                  }

                  // A fixed column for the glyph, with the glyph
                  // centred in it by its ink. See ui/GlyphIcon.qml:
                  // these glyphs share neither an advance nor an ink
                  // width, so a label anchored to the glyph's own
                  // right edge starts at a different x on every row.
                  Ui.GlyphIcon {
                    id: itemIcon
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(11)
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: entry.modelData.icon
                    size: Style.font.body
                    // On the accent fill the glyph is struck from
                    // onAccent, never from white: a light accent would
                    // swallow it.
                    color: entry.current ? Ui.Palette.onAccent : sidebar.app.muted
                  }

                  Text {
                    textFormat: Text.PlainText
                    anchors.left: itemIcon.right
                    anchors.leftMargin: Style.space(11)
                    anchors.right: itemCount.left
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.modelData.label
                    elide: Text.ElideRight
                    color: entry.current ? Ui.Palette.onAccent : sidebar.app.foreground
                    font.family: sidebar.app.fontFamily
                    font.pixelSize: Style.font.subtitle
                    font.bold: true
                  }

                  // How many settings under this item the search
                  // found. Only while searching: a count beside every
                  // item at rest is a number nobody asked for.
                  Text {
                    id: itemCount
                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(11)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: sidebar.app.searching && entry.modelData.matches > 0
                    text: entry.modelData.matches
                    color: entry.current ? Ui.Palette.onAccent : sidebar.app.accent
                    font.family: sidebar.app.fontFamily
                    font.pixelSize: Style.font.caption
                    font.bold: true
                  }
                }

                // The pages under the open item, and only when it
                // holds more than one: an item that is a page needs no
                // list of itself.
                Repeater {
                  model: entry.current && entry.modelData.pages.length > 1
                    ? entry.modelData.pages : []

                  delegate: Rectangle {
                    id: subPage
                    required property var modelData
                    readonly property bool current: modelData === sidebar.app.pageId
                    width: entry.width
                    implicitHeight: Style.spacing.controlHeight
                    radius: Style.cornerRadius
                    color: pageMouse.containsMouse ? Ui.Palette.hover : "transparent"

                    MouseArea {
                      id: pageMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: sidebar.app.pageId = subPage.modelData
                    }

                    // A tick rather than a fill: the item above is
                    // already filled, and two filled things one under
                    // the other read as two selections.
                    Rectangle {
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(18)
                      anchors.verticalCenter: parent.verticalCenter
                      width: Style.space(3)
                      height: Style.space(15)
                      radius: width
                      color: parent.current ? sidebar.app.accent : "transparent"
                    }

                    Text {
                      textFormat: Text.PlainText
                      anchors.left: parent.left
                      anchors.leftMargin: Style.space(32)
                      anchors.right: parent.right
                      anchors.rightMargin: Style.space(10)
                      anchors.verticalCenter: parent.verticalCenter
                      text: sidebar.app.pageTitles[subPage.modelData] !== undefined
                        ? sidebar.app.pageTitles[subPage.modelData] : subPage.modelData
                      elide: Text.ElideRight
                      color: parent.current ? sidebar.app.foreground : sidebar.app.muted
                      font.family: sidebar.app.fontFamily
                      font.pixelSize: Style.font.body
                      font.bold: parent.current
                    }
                  }
                }
              }
            }

            // The line the design draws under each cluster. Between
            // blocks only: a rule under the last one separates the
            // list from nothing.
            Item {
              width: parent.width
              implicitHeight: Style.space(12)
              visible: block.index < sidebar.app.sidebarBlocks.length - 1

              Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                height: Style.spacing.hairline
                color: sidebar.app.hairline
              }
            }
          }
        }

        // Said about the search rather than about any one item: an
        // emptied sidebar is otherwise a blank column that reads as a
        // window which failed to load.
        Text {
          textFormat: Text.PlainText
          width: parent.width
          visible: sidebar.app.searching && sidebar.app.sidebarBlocks.length === 0
          padding: Style.space(10)
          text: "Nothing here for what you typed."
          wrapMode: Text.WordWrap
          color: sidebar.app.muted
          font.family: sidebar.app.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }

  }
}
