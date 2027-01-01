// Frosted glass for a bar pill: the blurred wallpaper (frost.sh) behind it,
// cut to its corners with smooth edges. Goes inside the Rectangle it backs,
// whose own color must be "transparent" while `on`, as the tint has to be
// cut together with the glass (two soft edges on top of each other show a rim).
import QtQuick
import Quickshell.Widgets

ClippingRectangle {
  id: f
  required property Rectangle of
  required property color tint       // the pill's see-through fill
  readonly property bool on: Theme.frost !== "" && tint.a > 0 && tint.a < 1
  property real sx: 0                // where `of` is on the screen
  property real sy: 0
  property var scr
  anchors.fill: parent
  z: -1
  visible: on
  color: "transparent"
  topLeftRadius: of.topLeftRadius; topRightRadius: of.topRightRadius
  bottomLeftRadius: of.bottomLeftRadius; bottomRightRadius: of.bottomRightRadius
  Image {
    x: -f.sx; y: -f.sy
    width: f.scr?.width ?? 0; height: f.scr?.height ?? 0
    source: f.on ? Theme.frost : ""
    fillMode: Image.PreserveAspectCrop   // like swaybg's fill
    smooth: true
  }
  Rectangle { anchors.fill: parent; color: f.tint }
}
