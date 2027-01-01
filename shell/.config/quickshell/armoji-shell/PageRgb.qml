// Spotlight page: the PC's lights (OpenRGB) and the keyboard's. Only writes the settings file;
// sway/scripts/rgb.py, started at login, follows it and drives the LEDs.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: pg
  required property var host
  implicitWidth: 640
  implicitHeight: col.implicitHeight

  readonly property string file: host.ctx.home + "/.local/state/armojidots/rgb"
  // same keys and defaults as rgb.py
  property var conf: ({ on: "on", effect: "flow", speed: "normal", bright: "100", color: "theme",
                        custom: "#ff0000", color2: "auto", custom2: "#0000ff", night: "on", night_from: "21", night_to: "5", keyboard: "off",
                        kb_effect: "flow", kb_speed: "normal" })
  readonly property bool on: conf.on === "on"
  readonly property bool keyboard: conf.keyboard === "on"
  readonly property bool night: conf.night === "on"
  property bool running: true

  FileView {
    path: pg.file
    printErrors: false
    onLoaded: {
      const c = Object.assign({}, pg.conf)
      for (const l of text().split("\n")) { const i = l.indexOf("="); if (i > 0) c[l.slice(0, i)] = l.slice(i + 1) }
      pg.conf = c
      pg.bright = Number(c.bright) / 100
      pg.hue = Math.max(0, Qt.color(c.custom).hsvHue)
      pg.hue2 = Math.max(0, Qt.color(c.custom2).hsvHue)
    }
  }
  Process {
    running: true
    command: ["pgrep", "-x", "openrgb"]
    onExited: code => pg.running = code === 0
  }
  function set(key, value) {
    conf = Object.assign({}, conf, { [key]: String(value) })
    Quickshell.execDetached(["sh", "-c", 'mkdir -p "${1%/*}" && printf "%s\\n" "$2" > "$1"', "sh", file,
      Object.keys(conf).map(k => k + "=" + conf[k]).join("\n")])
  }

  // while dragging; saved on release
  property real bright: 1
  property real hue: 0
  property real hue2: 0
  function hex(c) { return "#" + [c.r, c.g, c.b].map(x => Math.round(x * 255).toString(16).padStart(2, "0")).join("") }
  function hour(h) { return String(h).padStart(2, "0") + ":00" }

  Column {
    id: col
    width: parent.width
    spacing: 10
    UiRow {
      title: "PC"
      sub: pg.running ? "Fans, RAM, motherboard and graphics card" : "OpenRGB isn't running"
      UiToggle { checked: pg.on; onToggled: on => pg.set("on", on ? "on" : "off") }
    }
    RgbMotion {
      title: "PC effect"
      sub: "Graphics card stays still"
      enabled: pg.on
      effect: pg.conf.effect; speed: pg.conf.speed
      onEffectPicked: v => pg.set("effect", v)
      onSpeedPicked: v => pg.set("speed", v)
    }
    UiRow {
      title: "Keyboard"
      sub: "LEOBOG Hi75C Pro over USB"
      UiToggle { checked: pg.keyboard; onToggled: on => pg.set("keyboard", on ? "on" : "off") }
    }
    RgbMotion {
      title: "Keyboard effect"
      sub: "All colors only on Still"
      enabled: pg.keyboard
      effect: pg.conf.kb_effect; speed: pg.conf.kb_speed
      onEffectPicked: v => pg.set("kb_effect", v)
      onSpeedPicked: v => pg.set("kb_speed", v)
    }
    Column {
      width: parent.width
      spacing: 10
      enabled: pg.on || pg.keyboard
      opacity: enabled ? 1 : 0.4
      Behavior on opacity { Effects {} }
      UiRow {
        title: "Brightness"
        sub: Math.round(pg.bright * 100) + "%"
        UiTrack {
          id: track
          width: 300; height: 22
          frac: pg.bright
          MouseArea {
            anchors.fill: parent
            function set(m) { pg.bright = Math.round(Math.max(0.1, Math.min(1, (m.x - track.height / 2) / (width - track.height))) * 20) / 20 }
            onPressed: m => set(m)
            onPositionChanged: m => set(m)
            onReleased: pg.set("bright", Math.round(pg.bright * 100))
          }
        }
      }
      UiRow {
        title: "Color"
        sub: pg.conf.color === "theme" ? "Follows your theme" : "Your own"
        UiHue {
          visible: pg.conf.color === "custom"
          hue: pg.hue
          onMoved: h => pg.hue = h
          onDone: pg.set("custom", pg.hex(Qt.hsva(pg.hue, 1, 1, 1)))
        }
        UiSegment {
          options: ["Theme", "Custom"]
          current: pg.conf.color === "custom" ? 1 : 0
          onPicked: i => pg.set("color", i === 1 ? "custom" : "theme")
        }
      }
      UiRow {
        title: "Other colors"
        sub: pg.conf.color2 === "custom" ? "Your own" : pg.conf.color === "theme" ? "Up to 5 more from your wallpaper" : "One that goes with the first"
        UiHue {
          visible: pg.conf.color2 === "custom"
          hue: pg.hue2
          onMoved: h => pg.hue2 = h
          onDone: pg.set("custom2", pg.hex(Qt.hsva(pg.hue2, 1, 1, 1)))
        }
        UiSegment {
          options: ["Auto", "Custom"]
          current: pg.conf.color2 === "custom" ? 1 : 0
          onPicked: i => pg.set("color2", i === 1 ? "custom" : "auto")
        }
      }
      UiRow {
        title: "Off at night"
        sub: pg.night ? "Click a time to move it an hour" : "Lights stay on"
        Row {
          anchors.verticalCenter: parent.verticalCenter
          visible: pg.night
          spacing: 8
          UiButton { text: pg.hour(pg.conf.night_from); onClicked: pg.set("night_from", (Number(pg.conf.night_from) + 1) % 24) }
          UiLabel { anchors.verticalCenter: parent.verticalCenter; dim: true; text: "to" }
          UiButton { text: pg.hour(pg.conf.night_to); onClicked: pg.set("night_to", (Number(pg.conf.night_to) + 1) % 24) }
        }
        UiToggle { anchors.verticalCenter: parent.verticalCenter; checked: pg.night; onToggled: on => pg.set("night", on ? "on" : "off") }
      }
    }
  }
}
