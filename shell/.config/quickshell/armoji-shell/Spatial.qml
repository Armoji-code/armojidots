// Material 3 Expressive "spatial" spring: position, size, shape. Overshoots a
// little, and keeps its velocity when retargeted mid-flight.
// Damping ratio / stiffness are Google's tokens (Compose ExpressiveMotionTokens).
// Qt integrates springs in 16 ms steps, which eats half the bounce if they are
// just rescaled; spring/damping below make its steps land on the exact curve.
import QtQuick

SpringAnimation {
  property string speed: "default"     // fast (small controls) | default | slow (big panels)
  readonly property real ratio: speed === "fast" ? 0.6 : 0.8
  readonly property real stiffness: speed === "fast" ? 800 : speed === "slow" ? 200 : 380
  readonly property real step: 0.016 * Math.sqrt(stiffness)
  readonly property real decay: Math.exp(-ratio * step)
  damping: 1 - decay * decay
  spring: (1 + decay * decay - 2 * decay * Math.cos(step * Math.sqrt(1 - ratio * ratio))) / 0.016
  epsilon: 0.005
}
