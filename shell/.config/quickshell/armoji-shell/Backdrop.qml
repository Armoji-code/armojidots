// What is on the screen behind a panel, blurred, for Frost.qml. Taken once,
// when `active` turns on, so wait for `ready` before showing the panel (or it
// would be in its own picture). See frost.sh for why the compositor's own blur
// isn't used.
import QtQuick
import QtQuick.Effects
import Quickshell.Wayland

Item {
  id: b
  required property var screen
  property bool active: true
  readonly property bool ready: (load.item?.hasContent ?? false) || late
  readonly property Item picture: load.item?.hasContent ? out : null
  property bool late: false            // no capture: show the panel without glass
  onActiveChanged: late = false
  Timer { running: b.active && !b.ready; interval: 200; onTriggered: b.late = true }
  visible: false
  // a quarter of the screen's size is plenty for something this soft
  width: Math.round(screen.width / 4); height: Math.round(screen.height / 4)

  Loader {
    id: load
    anchors.fill: parent
    active: b.active
    sourceComponent: ScreencopyView { captureSource: b.screen; paintCursor: false }
    layer.enabled: b.active
    layer.smooth: true
  }
  MultiEffect {
    id: out
    anchors.fill: parent
    source: load
    autoPaddingEnabled: false
    blurEnabled: true
    blur: 1
    blurMax: 48
  }
}
