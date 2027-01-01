pragma Singleton
// The screen with keyboard focus, for windows that open "where you are".
// Tracks the output NAME from sway's own events instead of reading
// I3.focusedMonitor: in Quickshell 0.3.2 that can point at a monitor that was
// just deleted, and reading it segfaults the whole shell. Monitors waking from
// sleep unplug and replug, so that crashed the lock screen (red screen).
import QtQuick
import Quickshell
import Quickshell.I3
import Quickshell.Io

Singleton {
  id: fs
  property string output: ""
  readonly property var screen: Quickshell.screens.find(s => s?.name === fs.output) ?? Quickshell.screens[0] ?? null

  function refresh() { if (!query.running) query.running = true }
  Component.onCompleted: refresh()

  Connections {
    target: I3
    function onRawEvent(e) {
      if (e.type === "output") { fs.refresh(); return }
      if (e.type !== "workspace") return
      try {
        const d = JSON.parse(e.data)
        if (d.change === "focus" && d.current?.output) fs.output = d.current.output
      } catch (err) { fs.refresh() }
    }
  }
  Process {
    id: query
    command: ["swaymsg", "-r", "-t", "get_workspaces"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const o = JSON.parse(text).find(w => w.focused)?.output
          if (o) fs.output = o
        } catch (err) {}
      }
    }
  }
}
