// Material 3 Expressive "effects" motion for opacity and the like: never
// overshoots. Curves are the spec's equivalents of its critically damped springs.
import QtQuick

NumberAnimation {
  property string speed: "default"     // fast | default | slow
  duration: speed === "fast" ? 150 : speed === "slow" ? 300 : 200
  easing.type: Easing.BezierSpline
  easing.bezierCurve: speed === "fast" ? [0.31, 0.94, 0.34, 1, 1, 1] : speed === "slow" ? [0.34, 0.88, 0.34, 1, 1, 1] : [0.34, 0.8, 0.34, 1, 1, 1]
}
