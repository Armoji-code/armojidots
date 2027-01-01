// Notification center: Win+N / the bar bell. History newest first, DND,
// clear all. Esc or a click outside closes it.
import QtQuick
import Quickshell
import Quickshell.Wayland

LazyLoader {
  id: ld
  property bool leaving: false          // stays loaded while it slides out
  active: Notifs.centerOpen || leaving

  PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Wm.focusedName) ?? Quickshell.screens[0]
    WlrLayershell.namespace: "armoji-notif-center"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    // 0 closed → 1 open
    property real t: 0
    Component.onCompleted: { ld.leaving = true; t = Qt.binding(() => Notifs.centerOpen && back.ready ? 1 : 0) }
    Behavior on t { Spatial {} }
    onTChanged: if (!Notifs.centerOpen && t <= 0.01) Qt.callLater(() => { if (!Notifs.centerOpen) ld.leaving = false })

    Backdrop { id: back; screen: win.screen }

    MouseArea { anchors.fill: parent; enabled: Notifs.centerOpen; onClicked: Notifs.centerOpen = false }

    Rectangle {
      id: panel
      readonly property real pad: Theme.n("spContentPad", 10) + 4
      anchors { top: parent.top; right: parent.right; topMargin: 8; rightMargin: 12 - (1 - win.t) * 120 }
      width: 400
      height: Math.min(parent.height - 20, head.height + Math.max(30, list.contentHeight) + 3 * pad)
      Behavior on height { enabled: win.t > 0.9; Spatial {} }
      radius: Theme.n("spContentRadius", 16) + 4
      readonly property color fill: Theme.col("spBg", "bgPop")
      color: glass.on ? "transparent" : fill
      Frost {
        id: glass
        of: panel; tint: panel.fill; backdrop: back; scr: win.screen
        // the window starts below (or beside) the bar
        sx: panel.x + (BarConfig.edge === "left" ? Theme.barZone : 0); sy: panel.y + (BarConfig.edge === "top" ? Theme.barZone : 0)
      }
      border.width: Theme.edge("spBorder")
      border.color: Theme.rim(fill, Theme.col("spBorder", "transparent"))
      focus: true
      Keys.onEscapePressed: Notifs.centerOpen = false
      MouseArea { anchors.fill: parent }   // swallow clicks

      opacity: Math.max(0, Math.min(1, win.t * 1.3))

      Item {
        id: head
        x: panel.pad; y: panel.pad
        width: panel.width - 2 * panel.pad; height: 32
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: "Notifications"
          color: Theme.fg
          // same face as Spotlight's page titles (dot-matrix on Nothing OS)
          font.family: Theme.n("spPageTitleFont", Theme.n("spTitleFont", Theme.font))
          font.pixelSize: 16
          font.weight: Font.Medium
        }
        Row {
          anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          spacing: 10
          // icon buttons: round = do not disturb (bell-off, lit while on), rounded square = clear
          Rectangle {
            id: dndBtn
            // M3 toggle: round when off, squarer when on, squarest while pressed
            width: 28; height: 28; radius: dndMa.pressed ? 6 : Notifs.dnd ? 9 : 14
            Behavior on radius { Spatial { speed: "fast" } }
            Behavior on color { Tint {} }
            anchors.verticalCenter: parent.verticalCenter
            color: Notifs.dnd ? Qt.alpha(Theme.accent, dndMa.containsMouse ? 0.42 : 0.3)
                 : dndMa.containsMouse ? Theme.chipHover : Theme.chipBg
            border.width: Notifs.dnd ? 1 : Theme.line("spBorder")
            border.color: Notifs.dnd ? Qt.alpha(Theme.accent, 0.5) : Theme.col("spBorder", "transparent")
            Text { anchors.centerIn: parent; text: Notifs.dnd ? "\u{f009b}" : "\u{f009a}"; color: Theme.fg; font.family: "JetBrainsMono Nerd Font Propo"; font.pixelSize: 15 }
            MouseArea { id: dndMa; anchors.fill: parent; hoverEnabled: true; onClicked: Notifs.setDnd(!Notifs.dnd) }
            TipHost { target: dndBtn; hovered: dndMa.containsMouse; text: Notifs.dnd ? "Do not disturb: on" : "Do not disturb: off" }
          }
          Rectangle {
            id: clrBtn
            width: 28; height: 28; radius: Theme.morph(Theme.ctl(28), clearMa.pressed)
            Behavior on radius { Spatial { speed: "fast" } }
            Behavior on color { Tint {} }
            scale: clearMa.pressed ? 0.88 : 1
            Behavior on scale { Spatial { speed: "fast" } }
            anchors.verticalCenter: parent.verticalCenter
            opacity: Notifs.count > 0 ? 1 : 0.4
            color: clearMa.containsMouse ? Theme.chipHover : Theme.chipBg
            border.width: Theme.line("spBorder")
            border.color: Theme.col("spBorder", "transparent")
            Text { anchors.centerIn: parent; text: "\u{f0a7a}"; color: Theme.fg; font.family: "JetBrainsMono Nerd Font Propo"; font.pixelSize: 15 }
            MouseArea { id: clearMa; anchors.fill: parent; hoverEnabled: true; enabled: Notifs.count > 0; onClicked: Notifs.clear() }
            TipHost { target: clrBtn; hovered: clearMa.containsMouse; text: "Clear all" }
          }
        }
      }

      ListView {
        id: list
        anchors { top: head.bottom; topMargin: panel.pad; left: parent.left; right: parent.right; bottom: parent.bottom
                  leftMargin: panel.pad; rightMargin: panel.pad; bottomMargin: panel.pad }
        clip: true
        spacing: 8
        model: ScriptModel { values: Notifs.list }
        add: Transition {
          SpatialCurve { property: "scale"; from: 0.8; to: 1 }
          Effects { property: "opacity"; from: 0; to: 1 }
        }
        displaced: Transition {
          SpatialCurve { properties: "x,y" }
          Effects { property: "opacity"; to: 1 }
        }
        remove: Transition {
          Effects { property: "x"; to: list.width; speed: "slow" }
          Effects { property: "opacity"; to: 0 }
        }
        boundsBehavior: Flickable.StopAtBounds
        delegate: NotifCard {
          required property var modelData
          n: modelData
          width: list.width
        }
        UiLabel {
          visible: Notifs.count === 0
          y: 4
          dim: true
          text: "No notifications"
        }
      }
    }
  }
}
