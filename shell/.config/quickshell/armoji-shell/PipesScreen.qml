// The idle / lock screen: pipes and nothing else. With a password (`secure`)
// typing brings up a small field at the bottom; without one, any input ends it.
// Shared by LockSurface.qml (password) and Screensaver.qml (no password).
import QtQuick

Rectangle {
  id: ps
  required property var lock         // Lock.qml: typed password + state
  property bool secure: false
  property bool running: true
  color: Qt.alpha(Theme.bg, 1)

  Pipes { anchors.fill: parent; running: ps.running }

  // the keypress / nudge that opened this must not close it again
  property bool armed: false
  Timer { running: true; interval: 500; onTriggered: ps.armed = true }
  function wake() { if (!secure && armed) lock.close() }

  Item {
    id: input
    focus: true
    Keys.onPressed: e => {
      e.accepted = true
      if (!ps.secure) { ps.wake(); return }
      if (ps.lock.state === "checking") return
      if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) ps.lock.submit()
      else if (e.key === Qt.Key_Escape) ps.lock.type("")
      else if (e.key === Qt.Key_Backspace) ps.lock.type((e.modifiers & Qt.ControlModifier) ? "" : ps.lock.buffer.slice(0, -1))
      else if (e.text && e.text.charCodeAt(0) >= 32) ps.lock.type(ps.lock.buffer + e.text)
    }
  }
  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.BlankCursor
    property var from: null          // a few px of slack: a bumped desk isn't input
    onPositionChanged: m => {
      if (!from || !ps.armed) from = Qt.point(m.x, m.y)
      else if (Math.abs(m.x - from.x) + Math.abs(m.y - from.y) > 12) ps.wake()
    }
    onPressed: { input.forceActiveFocus(); ps.wake() }
    onWheel: ps.wake()
  }

  // ── password field: only there while it's being used ──
  Rectangle {
    id: field
    readonly property bool wrong: ps.lock.state === "wrong"
    readonly property bool shown: ps.secure && (ps.lock.buffer !== "" || ps.lock.state !== "")
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Math.round(parent.height * 0.06) }
    width: 260; height: 42
    radius: Math.min(Theme.n("spSearchRadius", 20), height / 2)
    color: Qt.alpha(Theme.bg, 0.92)
    border.width: 1
    border.color: wrong ? Qt.alpha("#e06c75", 0.8) : Qt.alpha(Theme.accent, 0.5)
    opacity: shown ? 1 : 0
    visible: opacity > 0
    property real dx: 0
    transform: Translate { x: field.dx; y: field.shown ? 0 : 12; Behavior on y { Spatial {} } }
    Behavior on opacity { Effects {} }

    // knocked aside, it rings out (looser than Spatial's springs on purpose)
    SpringAnimation { id: shake; target: field; property: "dx"; from: -16; to: 0; spring: 28; damping: 0.22; epsilon: 0.2 }
    Connections { target: ps.lock; function onFailsChanged() { shake.restart() } }

    Row {     // one dot per character
      anchors.centerIn: parent
      spacing: 7
      Repeater {
        model: Math.min(ps.lock.buffer.length, 14)
        Rectangle {
          width: 8; height: width; radius: Theme.ctl(height)
          color: Theme.accent
          opacity: ps.lock.state === "checking" ? 0.4 : 1
          scale: 0
          Spatial on scale { to: 1; speed: "fast" }
        }
      }
    }
    Text {
      visible: field.wrong
      anchors.centerIn: parent
      text: ps.lock.why
      color: "#e06c75"
      font.family: Theme.font
      font.pixelSize: 13
    }
  }
}
