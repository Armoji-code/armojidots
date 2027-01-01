// The settings hub as Android-style quick settings (packs with quickTiles):
// Wi-Fi / Bluetooth switches, a volume slider, then plain tiles. Round
// buttons act; the rest of a tile opens its page. `hub` = PageHub (status).
import QtQuick
import Quickshell.Networking

Column {
  id: q
  required property var hub
  readonly property real gap: 8
  width: 620
  spacing: gap
  function open(page) { hub.host.openPage(page) }
  function info(page) { return hub.tiles.find(t => t[0] === page) }

  component RoundButton: Rectangle {
    id: rb
    property string icon
    property bool on: false
    signal clicked()
    // M3 toggle button: round = off, rounded square = on, squarer while pressed
    width: 48; height: 48; radius: rbMa.pressed ? 10 : on ? 16 : 24
    Behavior on radius { Spatial { speed: "fast" } }
    scale: rbMa.pressed ? 0.92 : 1
    Behavior on scale { Spatial { speed: "fast" } }
    color: on ? Theme.accent : rbMa.containsMouse ? "#40ffffff" : Theme.chipHover
    Behavior on color { Tint {} }
    UiIcon { anchors.centerIn: parent; name: rb.icon; size: 28; color: rb.on ? Theme.onAccent : Theme.fg }
    MouseArea { id: rbMa; anchors.fill: parent; hoverEnabled: true; onClicked: rb.clicked() }
  }

  Row {
    id: swRow
    property int down: -1              // pressed tile
    spacing: q.gap
    Repeater {
      model: ["wifi", "bluetooth"]
      Rectangle {
        id: sw
        required property string modelData
        readonly property bool wifi: modelData === "wifi"
        readonly property bool on: wifi ? Networking.wifiEnabled : (q.hub.ad?.enabled ?? false)
        required property int index
        width: Theme.squish(index, swRow.down, 2, (q.width - q.gap) / 2, 0.06); height: 68
        Behavior on width { Spatial { speed: "fast" } }
        radius: swMa.pressed ? 20 : height / 2
        Behavior on radius { Spatial { speed: "fast" } }
        color: swMa.containsMouse ? Theme.chipHover : on ? Theme.selBg : Theme.chipBg
        Behavior on color { Tint {} }
        MouseArea { id: swMa; anchors.fill: parent; hoverEnabled: true; onPressedChanged: swRow.down = pressed ? sw.index : -1; onClicked: q.open(sw.modelData) }
        RoundButton {
          id: swBtn
          x: 10; anchors.verticalCenter: parent.verticalCenter
          icon: q.info(sw.modelData)[1]
          on: sw.on
          onClicked: {
            if (sw.wifi) Networking.wifiEnabled = !Networking.wifiEnabled
            else if (q.hub.ad) q.hub.ad.enabled = !q.hub.ad.enabled
          }
        }
        Column {
          anchors { left: swBtn.right; leftMargin: 14; right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter }
          spacing: 3
          UiLabel { width: parent.width; text: q.hub.host.titles[sw.modelData]; font.pixelSize: 15 }
          UiLabel { width: parent.width; dim: true; text: q.info(sw.modelData)[2] }
        }
      }
    }
  }

  Rectangle {
    id: vol
    readonly property var audio: q.hub.sink?.audio ?? null
    readonly property real v: audio?.volume ?? 0
    readonly property bool muted: audio?.muted ?? false
    width: q.width; height: 68
    radius: height / 2
    color: volMa.containsMouse ? Theme.chipHover : Theme.chipBg
    Behavior on color { Tint {} }
    function set(x) { if (audio) audio.volume = Math.max(0, Math.min(1, Math.round(x * 100) / 100)) }
    MouseArea {
      id: volMa
      anchors.fill: parent
      hoverEnabled: true
      onClicked: q.open("audio")
    }
    RoundButton {
      id: volBtn
      x: 10; anchors.verticalCenter: parent.verticalCenter
      icon: "audio-volume-high"
      on: vol.audio !== null && !vol.muted
      onClicked: if (vol.audio) vol.audio.muted = !vol.muted
    }
    UiLabel {
      id: dev
      anchors { left: volBtn.right; leftMargin: 14; right: num.left; rightMargin: 16; top: parent.top; topMargin: 13 }
      dim: true
      text: q.hub.sink ? (vol.muted ? "Muted" : q.hub.sink.description || q.hub.sink.name) : "No output"
    }
    UiTrack {
      id: track
      anchors { left: dev.left; right: dev.right; bottom: parent.bottom; bottomMargin: 14 }
      opacity: vol.muted ? 0.45 : 1
      frac: Math.min(1, vol.v)
      MouseArea {
        anchors { fill: parent; margins: -6 }
        onPressed: m => vol.set((m.x - 6) / track.width)
        onPositionChanged: m => vol.set((m.x - 6) / track.width)
        onWheel: w => vol.set(vol.v + (w.angleDelta.y > 0 ? 0.05 : -0.05))
      }
    }
    Text {      // the one dot-matrix number on this page
      id: num
      anchors { right: parent.right; rightMargin: 26; verticalCenter: parent.verticalCenter }
      width: 64
      horizontalAlignment: Text.AlignRight
      text: Math.round(vol.v * 100)
      color: vol.muted ? Theme.muted : Theme.fg
      font.family: Theme.n("numFont", Theme.font)
      font.pixelSize: 38
    }
  }

  Row {
    id: tileRow
    property int down: -1              // pressed tile
    spacing: q.gap
    Repeater {
      model: ["monitors", "customize", "layout", "idle"]
      Rectangle {
        id: tile
        required property string modelData
        required property int index
        width: Theme.squish(index, tileRow.down, 4, (q.width - 3 * q.gap) / 4); height: 96
        Behavior on width { Spatial { speed: "fast" } }
        radius: Theme.morphCard(Theme.cardRadius, tileMa.pressed)
        Behavior on radius { Spatial { speed: "fast" } }
        color: tileMa.containsMouse ? Theme.chipHover : Theme.chipBg
        Behavior on color { Tint {} }
        UiIcon { x: 12; y: 10; name: q.info(tile.modelData)[1]; size: 28 }
        Column {
          anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 14; rightMargin: 10; bottomMargin: 11 }
          spacing: 2
          UiLabel { width: parent.width; text: q.hub.host.titles[tile.modelData]; font.pixelSize: 14 }
          UiLabel { width: parent.width; dim: true; font.pixelSize: 11; text: q.info(tile.modelData)[2] }
        }
        MouseArea { id: tileMa; anchors.fill: parent; hoverEnabled: true; onPressedChanged: tileRow.down = pressed ? tile.index : -1; onClicked: q.open(tile.modelData) }
      }
    }
  }

  Row {
    id: smallRow
    property int down: -1              // pressed tile
    spacing: q.gap
    Repeater {
      model: ["power", "keys", "updates"]
      Rectangle {
        id: small
        required property string modelData
        required property int index
        width: Theme.squish(index, smallRow.down, 3, (q.width - 2 * q.gap) / 3); height: 48
        Behavior on width { Spatial { speed: "fast" } }
        radius: Theme.morphCard(Theme.cardRadius, smallMa.pressed)
        Behavior on radius { Spatial { speed: "fast" } }
        color: smallMa.containsMouse ? Theme.chipHover : Theme.chipBg
        Behavior on color { Tint {} }
        UiIcon { id: smallIc; x: 12; anchors.verticalCenter: parent.verticalCenter; name: q.info(small.modelData)[1]; size: 24 }
        UiLabel { anchors { left: smallIc.right; leftMargin: 10; verticalCenter: parent.verticalCenter }
                  text: q.hub.host.titles[small.modelData]; font.pixelSize: 14 }
        MouseArea { id: smallMa; anchors.fill: parent; hoverEnabled: true; onPressedChanged: smallRow.down = pressed ? small.index : -1; onClicked: q.open(small.modelData) }
      }
    }
  }
}
