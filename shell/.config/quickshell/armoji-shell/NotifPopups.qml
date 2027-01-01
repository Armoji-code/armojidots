// Notification toasts, top-right under the bar on the focused screen.
// The window only takes input where the cards are.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
  id: win
  readonly property real room: 16      // left of the cards: springs overshoot into it
  screen: Quickshell.screens.find(s => s.name === Wm.focusedName) ?? Quickshell.screens[0]
  visible: Notifs.popups.length > 0 || leave.running
  WlrLayershell.namespace: "armoji-notif"
  WlrLayershell.layer: WlrLayer.Overlay
  anchors { top: true; right: true }
  margins { top: 8; right: 12 }
  implicitWidth: 380 + room
  // grows at once, shrinks only after the leaving card is gone
  property real held: 1
  implicitHeight: Math.max(1, stack.contentHeight, held)
  color: "transparent"
  mask: Region { x: win.room; width: stack.width; height: stack.contentHeight }
  Timer { id: leave; interval: 400; onTriggered: win.held = stack.contentHeight }
  Connections { target: Notifs; function onPopupsChanged() { win.held = Math.max(win.held, stack.contentHeight); leave.restart() } }

  Backdrop { id: back; screen: win.screen; active: win.visible }

  ListView {
    id: stack
    x: win.room
    width: 380; height: 2000          // the window clips; a list only as tall as its cards drops the ones being pushed down
    interactive: false
    spacing: 8
    model: ScriptModel { values: back.ready ? Notifs.popups : [] }   // keeps cards that stay
    delegate: NotifCard {
      required property var modelData
      n: modelData
      popup: true
      backdrop: back; scr: win.screen
      sx: win.screen.width - (BarConfig.edge === "right" ? Theme.barZone : 0) - win.margins.right - win.width + win.room + x
      sy: (BarConfig.edge === "top" ? Theme.barZone : 0) + win.margins.top + y
      width: stack.width
    }
    // spring in from the right; the others make room; leave the way they came
    add: Transition {
      SpatialCurve { property: "x"; from: 380; to: 0 }
      Effects { property: "opacity"; from: 0; to: 1 }
    }
    displaced: Transition {
      SpatialCurve { properties: "x,y" }
      Effects { property: "opacity"; to: 1 }
    }
    remove: Transition {
      Effects { property: "x"; to: 380; speed: "slow" }
      Effects { property: "opacity"; to: 0 }
    }
  }
}
