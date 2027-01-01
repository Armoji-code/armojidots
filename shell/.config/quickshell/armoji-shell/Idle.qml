pragma Singleton
// Idle settings, set from Spotlight's Idle page (and the bar's idle button).
// Pipes screen (Lock.qml) after saverMin, with or without a password; screens
// off after offMin until input. Apps' idle inhibitors (fullscreen video) hold
// both off.
// swayidle only does lock-before-sleep. Saved in ~/.local/state/armojidots/idle.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Singleton {
  id: idl
  readonly property string file: Quickshell.env("HOME") + "/.local/state/armojidots/idle"
  property bool saverOn: true
  property int saverMin: 2
  property bool password: true       // the pipes screen asks for it
  property bool offOn: true
  property int offMin: 10

  FileView {
    path: idl.file
    printErrors: false
    onLoaded: {
      const kv = {}
      for (const l of text().split("\n")) { const i = l.indexOf("="); if (i > 0) kv[l.slice(0, i)] = l.slice(i + 1) }
      if (kv.saver) idl.saverOn = kv.saver === "on"
      if (kv.saver_min) idl.saverMin = Number(kv.saver_min)
      if (kv.password) idl.password = kv.password === "on"
      if (kv.off) idl.offOn = kv.off === "on"
      if (kv.off_min) idl.offMin = Number(kv.off_min)
    }
  }
  function set(key, value) {
    idl[key] = value
    const t = ["saver=" + (saverOn ? "on" : "off"), "saver_min=" + saverMin,
               "password=" + (password ? "on" : "off"),
               "off=" + (offOn ? "on" : "off"), "off_min=" + offMin].join("\n")
    Quickshell.execDetached(["sh", "-c", 'mkdir -p "${1%/*}" && printf "%s\\n" "$2" > "$1"', "sh", file, t])
  }

  Variants {     // a new monitor per delay: a running one ignores a changed timeout
    model: idl.offOn ? [idl.offMin] : []
    IdleMonitor {
      required property int modelData
      timeout: modelData * 60
      onIsIdleChanged: Wm.screensPower(!isIdle)
    }
  }
}
