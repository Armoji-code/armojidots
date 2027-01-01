// On/off switch for Spotlight's pages.
import QtQuick

Rectangle {
  id: t
  property bool checked: false
  signal toggled(bool on)
  implicitWidth: 40
  implicitHeight: 22
  radius: Theme.n("togglePill", Theme.ctlPill) ? height / 2 : Theme.ctl(height)
  opacity: enabled ? 1 : 0.4
  color: checked ? Qt.alpha(Theme.accent, 0.55) : Theme.chipHover
  Behavior on color { Tint {} }
  Rectangle {
    // M3 switch: small thumb when off, larger when on, largest while pressed
    property real d: tMa.pressed ? t.height - 2 : t.checked ? t.height - 6 : t.height - 10
    property real cx: t.checked ? t.width - t.height / 2 : t.height / 2
    Behavior on d { Spatial { speed: "fast" } }
    Behavior on cx { Spatial { speed: "fast" } }
    width: d; height: d; radius: Math.min(d / 2, Theme.inner(t.radius, 3))
    x: cx - d / 2; y: (t.height - d) / 2
    color: Theme.fg
  }
  MouseArea { id: tMa; anchors.fill: parent; onClicked: t.toggled(!t.checked) }
}
