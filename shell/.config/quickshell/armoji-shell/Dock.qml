// ── armojidots · dock ───────────────────────────────────────────────
// Autohide dock of running windows. A 3px hotspot strip at the
// bottom edge (top when the bar is at the bottom) reveals it; it hides 1s after the pointer leaves. Windows are
// grouped per workspace into sub-pills, sidebars (app_id sidebar-*) get their
// own pill after a divider. Click focuses the window (sway jumps to it).
// Packs with iconPlate: round greyscale plates, a dot-matrix workspace number
// instead of sub-pills, and an accent dot under the focused window.
// One hotspot+dock pair per screen, each shows and hides on its own.
// Both surfaces stay mapped; the dock is click-through while hidden.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: root
  readonly property real icon: 40
  readonly property real magMax: 1.55          // peak icon scale
  readonly property real magSigma: 58          // px falloff of the bump
  readonly property real appPad: Theme.n("dockAppPad", 4)
  readonly property real wsPadY: Theme.n("dockWsPadY", 2)
  readonly property real padY: Theme.n("dockPadY", 6)
  readonly property real shelfH: icon + 2 * (appPad + wsPadY + padY)
  readonly property real headroom: Math.ceil(icon * (magMax - 1)) + 8   // + spring overshoot
  // the edge opposite a bottom bar; everything below anchors to `top ? top : bottom`
  readonly property bool top: BarConfig.edge === "bottom"

  property var groups: []                      // [{ sidebar, ws, apps: [{id, appId, title, focused}] }]
  // keep the icons when nothing changed: another screen's dock may be showing them
  function setGroups(g) { if (JSON.stringify(g) !== JSON.stringify(groups)) groups = g }

  // running windows from the sway tree (re-read on every reveal)
  Process {
    id: tree
    command: Wm.mango ? ["mmsg", "get", "all-clients"] : ["swaymsg", "-t", "get_tree"]
    stdout: StdioCollector { onStreamFinished: root.setGroups(Wm.mango ? root.parseMango(text) : root.parse(text)) }
  }
  function parse(text) {
    let t
    try { t = JSON.parse(text) } catch (e) { return [] }
    const byWs = {}, side = []
    const walk = (n, ws) => {
      if (n.type === "workspace") ws = n.name
      const name = n.app_id || n.window_properties?.class
      const leaf = !(n.nodes?.length || n.floating_nodes?.length)
      if (name && (n.type === "con" || n.type === "floating_con") && leaf
          && !name.startsWith("org.armojidots")) {
        const w = { id: n.id, appId: name, title: n.name || "", focused: !!n.focused }
        if (name.startsWith("sidebar-")) side.push(w)
        else (byWs[ws] = byWs[ws] || []).push(w)
      }
      for (const c of (n.nodes || []).concat(n.floating_nodes || [])) walk(c, ws)
    }
    walk(t, null)
    const key = ws => isNaN(parseInt(ws)) ? Infinity : parseInt(ws)   // scratchpad last
    const out = Object.keys(byWs).sort((a, b) => key(a) - key(b))
      .map(ws => ({ sidebar: false, ws: ws, apps: byWs[ws] }))
    if (side.length) out.push({ sidebar: true, apps: side })
    return out
  }

  // Mango: group clients by their first tag
  function parseMango(text) {
    let cs
    try { cs = JSON.parse(text).clients ?? [] } catch (e) { return [] }
    const byTag = {}, side = []
    for (const c of cs) {
      if (!c.appid || c.appid.startsWith("org.armojidots")) continue
      const w = { id: c.id, appId: c.appid, title: c.title || "", focused: !!c.is_focused }
      if (c.appid.startsWith("sidebar-")) side.push(w)
      else (byTag[c.tags?.[0] ?? 0] = byTag[c.tags?.[0] ?? 0] || []).push(w)
    }
    const out = Object.keys(byTag).sort((a, b) => a - b).map(t => ({ sidebar: false, ws: t, apps: byTag[t] }))
    if (side.length) out.push({ sidebar: true, apps: side })
    return out
  }

  function iconFor(appId) {
    const e = DesktopEntries.heuristicLookup(appId)
    return Quickshell.iconPath(e?.icon || appId, true) || Quickshell.iconPath("application-x-executable", true)
  }

  Variants {
    model: Quickshell.screens

    Scope {
      id: scr
      required property var modelData
      property bool shown: false
      function reveal() { hideT.stop(); if (!shown || !root.groups.length) { tree.running = true; shown = true } }
      function armHide() { hideT.restart() }
      Timer { id: hideT; interval: 1000; onTriggered: scr.shown = false }

      // reveal strip
      PanelWindow {
        screen: modelData
        WlrLayershell.namespace: "armoji-dock-hotspot"
        WlrLayershell.layer: WlrLayer.Top
        exclusionMode: ExclusionMode.Ignore
        anchors { top: root.top; bottom: !root.top; left: true; right: true }
        implicitHeight: 3
        color: "transparent"
        MouseArea {
          anchors.fill: parent
          hoverEnabled: true
          onEntered: scr.reveal()
          onExited: scr.armHide()
        }
      }

      PanelWindow {
        id: win
        screen: modelData
        WlrLayershell.namespace: "armoji-dock"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        anchors { top: root.top; bottom: !root.top; left: true; right: true }
        margins { top: root.top ? 8 : 0; bottom: root.top ? 0 : 8 }
        implicitHeight: root.shelfH + root.headroom
        color: "transparent"
        // input only where the dock is, and nowhere while hidden
        readonly property bool here: scr.shown && root.groups.length > 0   // no windows, no empty pill
        mask: Region { item: win.here ? hit : null }

        readonly property real t: slide.value
        FrameSpring { id: slide; target: win.here && back.ready ? 1 : 0 }
        Backdrop { id: back; screen: modelData; active: win.here || win.t > 0.01 }

        // pointer x in row coordinates, or -1e6 when away (no magnification)
        property real px: -1e6

        Item { id: hit; x: shelf.x; width: shelf.width; height: parent.height }
        // on the window root so it's an ancestor of every icon (Qt only
        // delivers hover to the hovered item's ancestors)
        HoverHandler {
          onHoveredChanged: {
            if (hovered) scr.reveal()
            else { win.px = -1e6; scr.armHide() }   // icons ease back to rest
          }
          onPointChanged: win.px = hovered ? point.position.x - shelf.x - row.x : -1e6
        }

        Rectangle {
          id: shelf
          anchors.horizontalCenter: parent.horizontalCenter
          y: root.top ? (1 - win.t) * -48 : win.height - root.shelfH + (1 - win.t) * 48
          opacity: Math.max(0, Math.min(1, win.t * 1.3))
          scale: 0.9 + 0.1 * win.t
          transformOrigin: root.top ? Item.Top : Item.Bottom
          width: row.width + 2 * Theme.n("dockPadX", 16)
          height: root.shelfH
          radius: Math.min(Theme.n("dockRadius", 999), height / 2)
          readonly property color fill: Theme.col("dockBg", "bgPop")
          color: glass.on ? "transparent" : fill
          Frost {
            id: glass
            of: shelf; tint: shelf.fill; backdrop: back; scr: win.screen
            sx: shelf.x; sy: shelf.y + (root.top ? 8 : win.screen.height - 8 - win.height)
          }
          border.width: Theme.edge("dockBorder")
          border.color: Theme.rim(fill, Theme.col("dockBorder", "transparent"))

          Row {
            id: row
            x: Theme.n("dockPadX", 16)
            anchors.bottom: root.top ? undefined : parent.bottom
            anchors.top: root.top ? parent.top : undefined
            anchors.bottomMargin: root.padY
            anchors.topMargin: root.padY
            spacing: Theme.n("dockWsGap", 6)

            Repeater {
              model: root.groups
              Row {
                id: grp
                required property var modelData
                required property int index
                anchors.bottom: root.top ? undefined : parent.bottom
                anchors.top: root.top ? parent.top : undefined
                spacing: Theme.n("dockWsGap", 6)

                Rectangle {   // divider before the sidebar pill
                  visible: grp.modelData.sidebar && grp.index > 0
                  width: 1; height: root.icon - 6
                  anchors.bottom: root.top ? undefined : parent.bottom
                  anchors.top: root.top ? parent.top : undefined
                  anchors.bottomMargin: root.wsPadY + 3
                  anchors.topMargin: root.wsPadY + 3
                  color: Theme.col("dockSep", "#40ffffff")
                }

                Text {        // workspace number; bright where the focus is
                  visible: Theme.iconPlate && !grp.modelData.sidebar
                  height: root.icon + 2 * (root.appPad + root.wsPadY)
                  anchors.bottom: root.top ? undefined : parent.bottom
                  anchors.top: root.top ? parent.top : undefined
                  verticalAlignment: Text.AlignVCenter
                  leftPadding: grp.index > 0 ? 8 : 4
                  text: isNaN(parseInt(grp.modelData.ws)) ? "–" : parseInt(grp.modelData.ws)
                  color: grp.modelData.apps.some(a => a.focused) ? Theme.fg : Theme.muted
                  font.family: Theme.n("numFont", Theme.font)
                  font.pixelSize: 22
                }

                Rectangle {   // per-workspace sub-pill (stays at rest height; icons rise out)
                  id: sub
                  anchors.bottom: root.top ? undefined : parent.bottom
                  anchors.top: root.top ? parent.top : undefined
                  width: apps.width + 2 * Theme.n("dockWsPadX", 6)
                  height: root.icon + 2 * (root.appPad + root.wsPadY)
                  radius: Math.min(Theme.n("dockWsRadius", 999), height / 2)
                  color: Theme.col("dockWsBg", "#12ffffff")

                  Row {
                    id: apps
                    x: Theme.n("dockWsPadX", 6)
                    anchors.bottom: root.top ? undefined : parent.bottom
                    anchors.top: root.top ? parent.top : undefined
                    anchors.bottomMargin: root.wsPadY
                    anchors.topMargin: root.wsPadY
                    spacing: Theme.n("dockAppGap", 4)

                    Repeater {
                      model: grp.modelData.apps
                      Rectangle {
                        id: app
                        required property var modelData
                        // eased Gaussian bump around the pointer
                        readonly property real c: grp.x + sub.x + apps.x + x + width / 2   // centre in row coords
                        readonly property real d: win.px - c
                        readonly property real s: 1 + mag.value
                        FrameSpring { id: mag; speed: "fast"; target: (root.magMax - 1) * Math.exp(-(app.d * app.d) / (2 * root.magSigma * root.magSigma)) }
                        readonly property real size: root.icon * s
                        anchors.bottom: root.top ? undefined : parent.bottom
                        anchors.top: root.top ? parent.top : undefined
                        width: size + 2 * root.appPad
                        height: width
                        radius: Theme.n("dockAppRadius", 12)
                        color: ma.containsMouse ? Qt.alpha(Theme.accent, Theme.n("dockAppHoverAlpha", 0.22)) : "transparent"
                        Behavior on color { Tint {} }

                        Loader {
                          anchors.centerIn: parent
                          active: Theme.iconPlate
                          sourceComponent: IconPlate {
                            source: root.iconFor(app.modelData.appId)
                            size: app.size
                            peak: root.icon * root.magMax
                            lit: ma.containsMouse
                            pressed: ma.pressed
                          }
                        }
                        Rectangle {   // focused window
                          visible: Theme.iconPlate && app.modelData.focused
                          anchors.horizontalCenter: parent.horizontalCenter
                          y: root.top ? -height - 2 : parent.height + 2
                          width: 4; height: 4; radius: 2
                          color: Theme.accent
                        }
                        Image {
                          visible: !Theme.iconPlate
                          anchors.centerIn: parent
                          width: app.size; height: app.size
                          // decode once at peak size, then just scale (themes ship
                          // different artwork per size, so re-lookups swapped icons)
                          sourceSize: Qt.size(root.icon * root.magMax * 2, root.icon * root.magMax * 2)
                          source: Theme.iconPlate ? "" : root.iconFor(app.modelData.appId)
                          smooth: true
                          mipmap: true
                        }
                        MouseArea {
                          id: ma
                          anchors.fill: parent
                          hoverEnabled: true
                          onClicked: {
                            scr.shown = false
                            Wm.focusWindow(app.modelData.id)
                          }
                        }
                        TipHost { target: app; above: !root.top; hovered: ma.containsMouse; text: app.modelData.title || app.modelData.appId }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
