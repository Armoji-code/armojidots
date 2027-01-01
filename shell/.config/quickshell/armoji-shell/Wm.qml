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
  property var monitors: []          // [{ name, active, tags: [{ index, is_active, is_urgent, client_count }] }]

  readonly property string focusedName: mango
    ? ((monitors.find(m => m.active) ?? monitors[0])?.name ?? "")   // follows the pointer, also onto an empty screen
    : FocusedScreen.output   // not I3.focusedMonitor: it can dangle after a hotplug and segfault the shell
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
  // restart the stream if it died (compositor reload)
  Timer { id: again; interval: 1000; onTriggered: monW.running = true }
}
