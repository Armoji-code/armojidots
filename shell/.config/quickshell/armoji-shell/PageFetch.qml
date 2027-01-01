// Customize › Fetch: the terminal greeting. Live preview, logo (OS logo, name,
// image, animation, either as ASCII) and the info lines: drag them between
// Shown and Available or up and down, or use their + / −.
// fetch.py does the work and hands back everything drawn here as JSON.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

Item {
  id: pg
  required property var host
  implicitWidth: 860
  implicitHeight: col.implicitHeight
  readonly property string script: host.ctx.home + "/.config/sway/scripts/fetch.py"

  property var st: null                // fetch.py's answer
  property var s: ({})                 // settings, ahead of st while it builds
  property var pending: ({})           // changes not sent yet
  property bool failed: false
  readonly property bool pic: s.logo === "image" || s.logo === "animated"
  readonly property string file: (s.logo === "animated" ? s.anim : s.image) ?? ""
  readonly property var pics: (st?.gallery ?? []).filter(g => g.animated === (s.logo === "animated"))

  function take(text) {
    try { st = JSON.parse(text); failed = false } catch (e) { failed = text !== ""; return }
    s = Object.assign({}, st.settings, pending)
    if (!lists.held) lists.load(s.items)
  }
  function set(k, v) {
    s = Object.assign({}, s, { [k]: v })
    pending = Object.assign({}, pending, { [k]: v })
    send()
  }
  // one build at a time; changes made meanwhile go together in the next
  function send() {
    if (proc.running || Object.keys(pending).length === 0) return
    proc.command = [script, "set", JSON.stringify(pending)]
    pending = {}
    proc.running = true
  }
  Process {
    id: proc
    command: [pg.script, "info"]
    running: true
    stdout: StdioCollector { onStreamFinished: pg.take(text) }
    onExited: code => { if (code !== 0) pg.failed = true; Qt.callLater(pg.send) }
  }
  // the file dialog can't open over Spotlight: close, pick, come back
  function add() {
    Quickshell.execDetached(["sh", "-c", '"$0" add >/dev/null; qs -c armoji-shell ipc call spotlight page fetch', script])
    host.close()
  }

  component Choice: Row {
    id: ch
    property string label
    property string key
    property var names: []
    property var values: []
    spacing: 12
    UiLabel { width: 60; anchors.verticalCenter: parent.verticalCenter; dim: true; text: ch.label }
    UiSegment {
      options: ch.names
      current: Math.max(0, ch.values.indexOf(pg.s[ch.key]))
      onPicked: i => pg.set(ch.key, ch.values[i])
    }
  }

  Column {
    id: col
    width: parent.width
    spacing: 14

    // ── preview: a terminal with the greeting in it ──
    Rectangle {
      id: term
      width: parent.width; height: 196
      radius: Theme.cardRadius
      color: Qt.alpha(pg.st?.bg ?? Theme.bg, 0.75)
      border.width: 1
      border.color: Theme.chipHover
      clip: true
      TextMetrics { id: cell; font.family: pg.st?.font ?? "monospace"; font.pixelSize: 13; text: "0000000000" }
      FontMetrics { id: line; font: cell.font }
      readonly property real cw: cell.advanceWidth / 10
      Row {
        id: shot
        readonly property var p: pg.st?.picture ?? null
        x: 20
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4 * term.cw
        transformOrigin: Item.Left
        scale: Math.min(1, (term.height - 24) / Math.max(1, height), (term.width - 40) / Math.max(1, width))
        opacity: proc.running && pg.st ? 0.55 : 1
        Behavior on opacity { Effects {} }
        AnimatedImage {
          visible: shot.p !== null
          width: (shot.p?.cols ?? 0) * term.cw; height: (shot.p?.rows ?? 0) * line.height
          source: shot.p ? "file://" + shot.p.path : ""
          fillMode: Image.PreserveAspectFit
          smooth: true; mipmap: true
          cache: false
        }
        Text { visible: text !== ""; text: pg.st?.logoHtml ?? ""; textFormat: Text.StyledText; font: cell.font; color: pg.st?.fg ?? Theme.fg }
        Text { text: pg.st?.info ?? ""; textFormat: Text.StyledText; font: cell.font; color: pg.st?.fg ?? Theme.fg }
      }
      UiLabel {
        anchors.centerIn: parent
        visible: pg.failed || !pg.st
        dim: true
        text: pg.failed ? "Couldn't build the fetch. Is fastfetch installed?" : "Loading…"
      }
    }

    Row {
      width: parent.width
      spacing: 20
      opacity: pg.st ? 1 : 0          // not with made-up choices while it loads
      Behavior on opacity { Effects {} }

      // ── left: logo ──
      Column {
        id: left
        width: (parent.width - 20) / 2
        spacing: 10
        UiLabel { head: true; text: "Logo" }
        UiSegment {
          id: kinds
          readonly property var values: ["os", "name", "image", "animated", "none"]
          options: ["OS logo", "Name", "Image", "Animated", "None"]
          current: Math.max(0, values.indexOf(pg.s.logo))
          onPicked: i => pg.set("logo", values[i])
        }
        Item {
          visible: pg.pic
          width: parent.width; height: 122
          Flickable {
            anchors.fill: parent
            contentWidth: shelf.width
            clip: true
            boundsBehavior: Flickable.DragAndOvershootBounds
            id: strip
            Glide { flick: strip }
            Row {
              id: shelf
              spacing: 10
              Repeater {
                model: pg.pics
                Item {
                  id: pc
                  required property var modelData
                  readonly property bool on: modelData.path === pg.file
                  width: 92; height: 116
                  scale: pcMa.pressed ? 0.95 : 1
                  Behavior on scale { Spatial { speed: "fast" } }
                  ClippingRectangle {
                    width: 92; height: 92
                    radius: Theme.cardRadius
                    color: Theme.chipBg
                    Image { anchors { fill: parent; margins: 4 } source: "file://" + pc.modelData.path; sourceSize: Qt.size(184, 184); fillMode: Image.PreserveAspectFit; asynchronous: true }
                  }
                  Rectangle {
                    width: 92; height: 92; radius: Theme.cardRadius
                    color: pc.on ? Theme.selBg : pcMa.containsMouse ? Theme.chipHover : "transparent"
                    border.width: pc.on ? 2 : 0
                    border.color: Theme.accent
                    Behavior on color { Tint {} }
                  }
                  UiLabel { y: 98; width: 92; horizontalAlignment: Text.AlignHCenter; dim: !pc.on; text: pc.modelData.name }
                  MouseArea { id: pcMa; anchors.fill: parent; hoverEnabled: true; onClicked: pg.set(pg.s.logo === "animated" ? "anim" : "image", pc.modelData.path) }
                }
              }
              UiCard {
                width: 92; height: 92
                hover: addMa.containsMouse
                pressed: addMa.pressed
                Column {
                  anchors.centerIn: parent
                  spacing: 2
                  Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰐕"; color: Theme.fg; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 22 }
                  UiLabel { dim: true; text: "Add" }
                }
                MouseArea { id: addMa; anchors.fill: parent; hoverEnabled: true; onClicked: pg.add() }
              }
            }
          }
        }
        Row {
          visible: pg.pic
          height: 30
          spacing: 12
          UiLabel { width: 60; anchors.verticalCenter: parent.verticalCenter; dim: true; text: "ASCII" }
          UiToggle { anchors.verticalCenter: parent.verticalCenter; checked: pg.s.ascii ?? false; onToggled: on => pg.set("ascii", on) }
          UiSegment {
            visible: pg.s.ascii ?? false
            readonly property var values: ["letters", "blocks", "dots"]
            options: ["Letters", "Blocks", "Dots"]
            current: Math.max(0, values.indexOf(pg.s.chars))
            onPicked: i => pg.set("chars", values[i])
          }
        }
        Choice { visible: pg.pic || pg.s.logo === "os"; label: "Color"; key: "color"; names: ["Original", "Theme"]; values: ["original", "theme"] }
        Choice { visible: pg.pic; label: "Size"; key: "size"; names: ["Small", "Medium", "Large"]; values: ["s", "m", "l"] }
        Choice { visible: pg.s.logo === "os"; label: "Size"; key: "size"; names: ["Small", "Large"]; values: ["s", pg.s.size === "l" ? "l" : "m"] }
        UiLabel { topPadding: 6; head: true; text: "Info style" }
        Choice { label: "Look"; key: "look"; names: ["Plain", "Aligned", "Tree", "Box"]; values: ["plain", "aligned", "tree", "box"] }
        Choice { label: "Labels"; key: "labels"; names: ["Icon + name", "Icons", "Names"]; values: ["both", "icons", "names"] }
        Choice { label: "Divider"; key: "sep"; names: ["Gap", ":", "→", "│"]; values: ["gap", "colon", "arrow", "line"] }
      }

      // ── right: what's in it ──
      Item {
        id: lists
        width: (parent.width - 20) / 2
        height: 400
        readonly property real rowH: 32
        readonly property real gap: 4
        readonly property real step: rowH + gap
        property var shown: []           // row keys: module id, blank lines "break#n"
        property var avail: []
        property int serial: 0
        // the row in hand
        property string held: ""
        property string from: ""         // shown | avail
        property string over: ""         // list under the pointer
        property int at: 0               // place it would take there
        property point pos
        property point grip

        function idOf(k) { return k.split("#")[0] }
        function rest(list) {            // everything not shown; a blank line can always be added
          const on = list.map(idOf)
          return Object.keys(pg.st?.modules ?? {}).filter(m => m !== "break" && !on.includes(m)).concat(["break#" + ++serial])
        }
        function load(items) {
          if (shown.map(idOf).join() === items.join() && avail.length) return
          shown = items.map(i => i === "break" ? "break#" + ++serial : i)
          avail = rest(shown)
        }
        function commit(list) {
          shown = list
          avail = rest(list)
          pg.set("items", list.map(idOf))
        }
        function add(k) { commit(shown.concat([k])) }
        function remove(k) { commit(shown.filter(x => x !== k)) }

        function grab(k, side, p, off) { held = k; from = over = side; grip = off; drag(p) }
        function drag(p) {
          pos = p
          const box = p.x < width / 2 ? shownBox : availBox
          over = p.x < width / 2 ? "shown" : "avail"
          const n = shown.filter(x => x !== held).length
          at = Math.max(0, Math.min(n, Math.round((p.y - grip.y - box.y + box.contentY) / step)))
        }
        function drop() {
          const k = held, side = over, i = at
          held = ""; over = ""
          if (side === "avail") { if (from === "shown") remove(k); return }
          const list = shown.filter(x => x !== k)
          list.splice(i, 0, k)
          if (list.join() !== shown.join()) commit(list)
        }
        function cancel() { held = ""; over = "" }
        // near an edge the list under the pointer scrolls
        Timer {
          running: lists.held !== ""
          repeat: true; interval: 16
          onTriggered: {
            const box = lists.over === "shown" ? shownBox : availBox, y = lists.pos.y - box.y
            const v = y < 30 ? -5 : y > box.height - 30 ? 5 : 0
            const to = Math.max(0, Math.min(box.contentHeight - box.height, box.contentY + v))
            if (v && to !== box.contentY) { box.contentY = to; lists.drag(lists.pos) }
          }
        }

        component Line: Rectangle {
          id: ln
          property string key
          property string side
          property bool lifted: false
          readonly property var mod: pg.st?.modules[lists.idOf(key)] ?? ({ icon: "", name: key })
          height: lists.rowH
          radius: Math.min(Theme.ctlRadius, height / 2)
          color: lifted ? Qt.tint(Theme.bg, Theme.selBg) : lnMa.containsMouse || lnBtn.containsMouse ? Theme.chipHover : Theme.chipBg
          border.width: lifted ? 1 : Theme.line("spBorder")
          border.color: lifted ? Theme.selBorder : Theme.col("spBorder", "transparent")
          Behavior on color { enabled: !ln.lifted; Tint {} }
          Text { id: dots; x: 10; anchors.verticalCenter: parent.verticalCenter; text: "󰇝"; color: Theme.muted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15 }
          Text { id: ic; x: 28; width: 20; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; text: ln.mod.icon; color: ln.side === "shown" ? Theme.accent : Theme.muted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 15 }
          UiLabel { anchors { left: ic.right; leftMargin: 6; right: btn.left; rightMargin: 4; verticalCenter: parent.verticalCenter } dim: ln.side !== "shown"; font.pixelSize: 13; text: ln.mod.name }
          MouseArea {
            id: lnMa
            anchors.fill: parent
            enabled: !ln.lifted
            hoverEnabled: true
            preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property point start
            onPressed: m => start = Qt.point(m.x, m.y)
            onPositionChanged: m => {
              if (!pressed) return
              const p = mapToItem(lists, m.x, m.y)
              if (lists.held === ln.key) lists.drag(p)
              else if (Math.abs(m.x - start.x) + Math.abs(m.y - start.y) > 6) lists.grab(ln.key, ln.side, p, start)
            }
            onReleased: if (lists.held === ln.key) lists.drop()
            onCanceled: lists.cancel()
          }
          Text {
            id: btn
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            text: ln.side === "shown" ? "󰍴" : "󰐕"
            color: lnBtn.containsMouse ? Theme.accent : Theme.muted
            font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14
            scale: lnBtn.pressed ? 0.7 : 1
            Behavior on scale { Spatial { speed: "fast" } }
            MouseArea { id: lnBtn; anchors { fill: parent; margins: -8 } enabled: !ln.lifted; hoverEnabled: true; onClicked: ln.side === "shown" ? lists.remove(ln.key) : lists.add(ln.key) }
          }
        }

        component Box: Flickable {
          id: bx
          property string side
          property var keys: []
          readonly property var rest: keys.filter(k => k !== lists.held)
          // room for the row in hand: always in Shown, in Available only for its own
          readonly property bool open: lists.held !== "" && lists.over === side && (side === "shown" || lists.from === "avail")
          readonly property int hole: !open ? -1 : side === "shown" ? lists.at : keys.indexOf(lists.held)
          y: 26
          width: (lists.width - 10) / 2; height: lists.height - y
          contentHeight: (rest.length + (open ? 1 : 0)) * lists.step
          clip: true
          boundsBehavior: Flickable.DragAndOvershootBounds
          Glide { flick: bx }
          Rectangle {                    // where it would land
            visible: bx.hole >= 0
            y: bx.hole * lists.step
            width: bx.width; height: lists.rowH
            radius: Math.min(Theme.ctlRadius, height / 2)
            color: Theme.selBg
            border.width: 1
            border.color: Theme.selBorder
            Behavior on y { Spatial { speed: "fast" } }
          }
          Repeater {
            model: ScriptModel { values: bx.keys }
            Line {
              id: row
              required property string modelData
              readonly property int i: bx.rest.indexOf(modelData)
              property bool placed: false
              key: modelData
              side: bx.side
              width: bx.width
              y: i < 0 ? y : (i + (bx.hole >= 0 && i >= bx.hole ? 1 : 0)) * lists.step
              opacity: i < 0 ? 0 : 1
              Component.onCompleted: Qt.callLater(() => placed = true)
              Behavior on y { enabled: row.placed; Spatial {} }
            }
          }
        }

        UiLabel { head: true; text: "Shown" }
        UiLabel { x: availBox.x; head: true; text: "Available" }
        Box { id: shownBox; side: "shown"; keys: lists.shown }
        Box { id: availBox; x: width + 10; side: "avail"; keys: lists.avail }
        UiLabel { visible: lists.shown.length === 0 && lists.held === ""; x: 10; y: 40; dim: true; text: "Drag something here" }

        Line {                           // the row in hand
          visible: lists.held !== ""
          lifted: true
          key: lists.held
          side: lists.over
          width: shownBox.width
          x: lists.pos.x - lists.grip.x; y: lists.pos.y - lists.grip.y
          z: 10
          scale: visible ? 1.04 : 1
          Behavior on scale { Spatial { speed: "fast" } }
        }
      }
    }
    UiLabel { dim: true; text: "New terminals show it. Images live in ~/Themes/Fetch; terminals other than kitty get a text version." }
  }
}
