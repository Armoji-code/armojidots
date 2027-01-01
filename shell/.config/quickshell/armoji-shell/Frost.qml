// Frosted glass for a pill or panel: what is behind it, blurred (the bar: the
// wallpaper from frost.sh; anything over windows: a `backdrop`, Backdrop.qml),
// cut to its corners with smooth edges. Goes inside the Rectangle it backs,
// whose own color must be "transparent" while `on`, as the tint has to be
// cut together with the glass (two soft edges on top of each other show a rim).
import QtQuick
import Quickshell.Widgets

ClippingRectangle {
  id: f
  required property Rectangle of
  required property color tint       // the pill's see-through fill
  readonly property bool on: (backdrop ? backdrop.picture !== null : Theme.frost !== "") && tint.a > 0 && tint.a < 1
  property real sx: 0                // where `of` is on the screen
  property real sy: 0
  property var scr
  property var backdrop: null
  anchors.fill: parent
  z: -1
  visible: on
  color: "transparent"
  topLeftRadius: of.topLeftRadius; topRightRadius: of.topRightRadius
  bottomLeftRadius: of.bottomLeftRadius; bottomRightRadius: of.bottomRightRadius
  Image {
    x: -f.sx; y: -f.sy
    width: f.scr?.width ?? 0; height: f.scr?.height ?? 0
    source: f.on && !f.backdrop ? Theme.frost : ""
    fillMode: Image.PreserveAspectCrop   // like swaybg's fill
    smooth: true
  }
  ShaderEffectSource {
    visible: f.backdrop !== null
    x: -f.sx; y: -f.sy
    width: f.scr?.width ?? 0; height: f.scr?.height ?? 0
    sourceItem: f.on ? f.backdrop?.picture ?? null : null
    smooth: true
  }
  Rectangle { anchors.fill: parent; color: f.tint }
}
