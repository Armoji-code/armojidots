// Hover tooltip beside a chip (`side`: below | above | left | right): fades
// and slides in. Rich text allowed.
import QtQuick
import Quickshell

PopupWindow {
  id: pw
  required property Item target
  required property string text
  property string side: "below"
  readonly property bool horiz: side === "left" || side === "right"
  anchor.item: target
  // The compositor centres it: moving the anchor along with the size sends two
  // repositions at once, and Qt then waits forever for the first one's answer
  // (the tooltip freezes and its old picture gets stretched)
  readonly property int edge: ({ below: Edges.Bottom, above: Edges.Top, left: Edges.Left, right: Edges.Right })[side]
  anchor.edges: edge
  anchor.gravity: edge
  anchor.rect.x: horiz ? -6 : 0
  anchor.rect.y: horiz ? 0 : -6
  Component.onCompleted: {   // the chip's size when it opened: a chip easing its width would do the same
    anchor.rect.width = target.width + (horiz ? 12 : 0)
    anchor.rect.height = target.height + (horiz ? 0 : 12)
  }
  implicitWidth: box.implicitWidth + (horiz ? 6 : 0)
  implicitHeight: box.implicitHeight + (horiz ? 0 : 6)
  color: "transparent"
  visible: true

  property real t: 0
  Spatial on t { from: 0; to: 1 }

  Rectangle {
    id: box
    x: pw.side === "right" ? pw.t * 6 : pw.side === "left" ? (1 - pw.t) * 6 : 0
    y: pw.side === "below" ? pw.t * 6 : pw.side === "above" ? (1 - pw.t) * 6 : 0
    // grows out of the chip it belongs to
    opacity: Math.min(1, pw.t * 1.5)
    scale: 0.8 + 0.2 * pw.t
    transformOrigin: ({ below: Item.Top, above: Item.Bottom, left: Item.Right, right: Item.Left })[pw.side]
    implicitWidth: label.implicitWidth + 20
    implicitHeight: label.implicitHeight + 12
    radius: Math.min(Theme.n("tipRadius", Theme.chipRadius + 6), 14)
    color: Qt.alpha(Theme.bg, 0.94)
    border.width: Theme.border.a > 0 ? 1 : 0
    border.color: Theme.rim(color, Theme.border)
    Text {
      id: label
      anchors.centerIn: parent
      text: pw.text
      textFormat: Text.StyledText
      color: Theme.fg
      font.family: Theme.font
      font.pixelSize: Theme.fontSize
    }
  }
}
