// Spatial.qml's spring, stepped on every drawn frame. Qt's SpringAnimation only
// moves every 16 ms (60 Hz on a 240 Hz screen) and starts over whenever its
// target changes, so something that follows the pointer stood still until the
// pointer did. Bind `target`, read `value`.
import QtQuick

FrameAnimation {
  id: f
  property real target: 0
  property real value: 0
  property string speed: "default"     // as in Spatial.qml
  property real velocity: 0
  readonly property real ratio: speed === "fast" ? 0.6 : 0.8
  readonly property real stiffness: speed === "fast" ? 800 : speed === "slow" ? 200 : 380
  running: false
  onTargetChanged: if (!running && target !== value) running = true
  onTriggered: {
    let v = value, u = velocity, left = Math.min(frameTime, 0.05)
    while (left > 0) {
      const dt = Math.min(left, 0.002)
      u += (stiffness * (target - v) - 2 * ratio * Math.sqrt(stiffness) * u) * dt
      v += u * dt
      left -= dt
    }
    if (Math.abs(target - v) < 0.001 && Math.abs(u) < 0.01) { v = target; u = 0; running = false }
    velocity = u
    value = v
  }
}
