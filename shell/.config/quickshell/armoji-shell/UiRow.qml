// Settings row for Spotlight's pages: title and note left, controls right.
import QtQuick

UiCard {
  id: r
  property string title
  property string sub
  default property alias controls: box.data
  width: parent?.width ?? 0; height: 64
  Column {
    anchors { left: parent.left; leftMargin: 16; right: box.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
    spacing: 2
    UiLabel { width: parent.width; text: r.title; font.pixelSize: 14 }
    UiLabel { width: parent.width; dim: true; text: r.sub }
  }
  Row {
    id: box
    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
    spacing: 10
  }
}
