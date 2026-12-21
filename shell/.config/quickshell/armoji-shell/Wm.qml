pragma Singleton
// Compositor adapter: the shell runs on SwayFX (Quickshell.I3) and MangoWM (mmsg).
// Picked by XDG_CURRENT_DESKTOP: a stale SWAYSOCK can linger in the systemd user env.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.I3

Singleton {
  id: wm
  readonly property bool mango: Quickshell.env("XDG_CURRENT_DESKTOP") === "mango"

  // Mango state, fed by `mmsg watch` streams
  property var monitors: []          // [{ name, tags: [{ index, is_active, is_urgent, client_count }] }]
  property string mangoFocused: ""   // monitor of the focused window

  readonly property string focusedName: mango
    ? (mangoFocused || (monitors[0]?.name ?? ""))
    : (I3.focusedMonitor?.name ?? "")
  function focusedScreen() { return Quickshell.screens.find(s => s.name === wm.focusedName) ?? Quickshell.screens[0] }

  readonly property string logoutCmd: mango ? "mmsg dispatch quit" : "swaymsg exit"
  function screensPower(on) {
    Quickshell.execDetached(mango ? ["wlopm", on ? "--on" : "--off", "*"]
                                  : ["swaymsg", "output * power " + (on ? "on" : "off")])
  }
  function focusWindow(id) {
    if (mango) Quickshell.execDetached(["mmsg", "dispatch", "focusid", "client," + id])
    else I3.dispatch("[con_id=" + id + "] focus")
  }

  Process {
    id: monW
    running: wm.mango
    command: ["mmsg", "watch", "all-monitors"]
    stdout: SplitParser { onRead: l => { try { wm.monitors = JSON.parse(l).monitors ?? [] } catch (e) {} } }
    onExited: if (wm.mango) again.start()
  }
  Process {
    id: focW
    running: wm.mango
    command: ["mmsg", "watch", "focusing-client"]
    stdout: SplitParser { onRead: l => { try { const m = JSON.parse(l).monitor; if (m) wm.mangoFocused = m } catch (e) {} } }
    onExited: if (wm.mango) again.start()
  }
  // restart a stream that died (compositor reload)
  Timer { id: again; interval: 1000; onTriggered: { monW.running = true; focW.running = true } }
}
