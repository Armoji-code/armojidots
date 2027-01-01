// Lock screen, one per screen: the pipes, with a password (PipesScreen.qml).
import QtQuick
import Quickshell.Wayland

WlSessionLockSurface {
  id: s
  required property var lock
  color: Qt.alpha(Theme.bg, 1)
  PipesScreen { anchors.fill: parent; lock: s.lock; secure: true }
}
