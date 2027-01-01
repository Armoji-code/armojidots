// The pipes screen without a password: a plain overlay on every screen (a
// real session lock would need a TTY to get out of if the shell crashed).
// Opened and closed by Lock.qml.
import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
  id: ss
  required property var lock
  readonly property bool on: lock.open
  // windows outlive `on` by the fade-out
  property bool mapped: false
  onOnChanged: if (on) mapped = true; else unmapT.restart()
  Timer { id: unmapT; interval: 300; onTriggered: ss.mapped = ss.on }

  Variants {
    model: ss.mapped ? Quickshell.screens : []
    PanelWindow {
      required property var modelData
      screen: modelData
      WlrLayershell.namespace: "armoji-screensaver"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: ss.on ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore
      anchors { top: true; bottom: true; left: true; right: true }
      color: "transparent"
      PipesScreen {
        anchors.fill: parent
        lock: ss.lock
        running: ss.on
        opacity: 0
        Component.onCompleted: opacity = Qt.binding(() => ss.on ? 1 : 0)
        Behavior on opacity { NumberAnimation { duration: ss.on ? 800 : 250; easing.type: Easing.OutCubic } }
      }
    }
  }
}
