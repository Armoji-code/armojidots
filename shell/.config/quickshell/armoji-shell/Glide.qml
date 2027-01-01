// Scrolling feel for a Flickable/ListView/GridView: content keeps sliding a
// little after a touchpad swipe or wheel notch, and stretches like rubber past
// its ends. Put one inside the view:  Glide { flick: theView }
// (Wayland touchpads send no momentum, and Qt itself stops dead at the ends.)
import QtQuick

MouseArea {
  id: g
  required property Flickable flick
  readonly property bool sideways: flick.contentWidth > flick.width && flick.contentHeight <= flick.height
  readonly property real len: sideways ? flick.width : flick.height
  readonly property real lo: sideways ? flick.originX : flick.originY
  readonly property real hi: lo + Math.max(0, (sideways ? flick.contentWidth : flick.contentHeight) - len)
  readonly property real slide: 0.15   // s the slide takes to fade (to a third)
  readonly property real notch: 70     // px per wheel notch

  property real v: 0                   // px/s
  property real last: 0                // where we left the content
  property real raw: 0                 // where the fingers are, unstretched
  property bool fingers: false
  property var trail: []               // [time, px] of the latest moves

  parent: flick
  anchors.fill: parent
  // between the view and its content: sliders in there get the wheel first,
  // Qt's own scrolling never does
  Component.onCompleted: flick.contentItem.z = 1
  acceptedButtons: Qt.NoButton

  function pos() { return sideways ? flick.contentX : flick.contentY }
  function put(p) { if (sideways) flick.contentX = p; else flick.contentY = p; last = p }
  // px pulled past an end ⇄ px shown (never more than the view's height)
  function give(r) { return len * (1 - 1 / (r * 0.5 / len + 1)) }
  function pull(d) { return len / 0.5 * (1 / (1 - Math.min(d / len, 0.95)) - 1) }
  function stretched(r) { return r < lo ? lo - give(lo - r) : r > hi ? hi + give(r - hi) : r }
  function unstretched(p) { return p < lo ? lo - pull(lo - p) : p > hi ? hi + pull(p - hi) : p }

  function drag(d) {
    if (!fingers) { fingers = true; run.stop(); v = 0; trail = []; raw = unstretched(pos()) }
    raw += d
    put(stretched(raw))
    const now = Date.now()
    trail = trail.filter(t => now - t[0] < 80).concat([[now, d]])
  }
  function lift() {
    if (!fingers) return
    fingers = false
    const now = Date.now(), t = trail
    const span = t.length > 1 && now - t[t.length - 1][0] < 60 ? t[t.length - 1][0] - t[0][0] : 0
    // the first move happened before the span started
    v = span > 0 ? t.slice(1).reduce((a, m) => a + m[1], 0) / span * 1000 : 0
    if (last < lo || last > hi) v *= 0.3
    go()
  }
  function kick(d) { fingers = false; if (!run.running || d * v < 0) v = 0; v += d / slide; go() }
  function go() { v = Math.max(-4000, Math.min(4000, v)); last = pos(); run.start() }

  onWheel: w => {
    if (hi <= lo) { w.accepted = false; return }
    const side = sideways && Math.abs(w.pixelDelta.x || w.angleDelta.x) > Math.abs(w.pixelDelta.y || w.angleDelta.y)
    const px = side ? w.pixelDelta.x : w.pixelDelta.y, an = side ? w.angleDelta.x : w.angleDelta.y
    if (w.phase === Qt.ScrollEnd) lift()
    else if (w.phase !== Qt.NoScrollPhase) { if (px) drag(-px) }
    // no phases: a wheel (8 angle units a pixel), or a TrackPoint (12), which
    // moves like fingers but never says when it stops
    else if (px && Math.abs(an) > 10 * Math.abs(px)) { drag(-px); noEnd.restart() }
    else if (an) kick(-an / 120 * notch)
  }
  Timer { id: noEnd; interval: 60; onTriggered: g.lift() }

  FrameAnimation {
    id: run
    onTriggered: {
      const dt = Math.min(frameTime, 0.05)
      let p = g.pos()
      if (Math.abs(p - g.last) > 1 || g.flick.dragging) { stop(); return }   // someone else moved it
      const end = p < g.lo ? g.lo : p > g.hi ? g.hi : null
      if (end === null) {
        const k = Math.exp(-dt / g.slide)
        p += g.v * g.slide * (1 - k); g.v *= k
        if (Math.abs(g.v) < 8 && p >= g.lo && p <= g.hi) stop()
      } else {
        // critically damped spring back to the end
        const w = 16, x = p - end, b = g.v + w * x, e = Math.exp(-w * dt)
        p = end + (x + b * dt) * e; g.v = (g.v - w * b * dt) * e
        if (Math.abs(p - end) < 0.3 && Math.abs(g.v) < 8 || (p - end) * x < 0) { p = end; stop() }
      }
      g.put(p)
    }
  }
}
