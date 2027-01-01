// Spatial.qml's default spring as a timed curve (the spec's own equivalent),
// for ListView transitions: Qt's SpringAnimation loses moves there.
import QtQuick

NumberAnimation {
  duration: 500
  easing.type: Easing.BezierSpline
  easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1]
}
