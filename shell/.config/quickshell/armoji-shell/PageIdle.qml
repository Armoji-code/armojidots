// Spotlight page: what happens when the computer sits idle (Idle.qml).
import QtQuick

Item {
  id: pg
  required property var host
  implicitWidth: 600
  implicitHeight: col.implicitHeight

  Column {
    id: col
    width: parent.width
    spacing: 10
    Repeater {
      model: [["saverOn", "saverMin", "Idle screen", "When you're away", [1, 2, 5, 10]],
              ["offOn", "offMin", "Screen off", "Displays sleep until input", [5, 10, 15, 30]]]
      UiCard {
        required property var modelData
        width: col.width; height: 64
        Column {
          anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
          spacing: 2
          UiLabel { text: modelData[2]; font.pixelSize: 14 }
          UiLabel { dim: true; text: modelData[3] }
        }
        Row {
          anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
          spacing: 14
          UiSegment {
            anchors.verticalCenter: parent.verticalCenter
            enabled: Idle[modelData[0]]
            opacity: enabled ? 1 : 0.4
            options: modelData[4].map(m => m + " min")
            current: Math.max(0, modelData[4].indexOf(Idle[modelData[1]]))
            onPicked: i => Idle.set(modelData[1], modelData[4][i])
          }
          UiToggle {
            anchors.verticalCenter: parent.verticalCenter
            checked: Idle[modelData[0]]
            onToggled: on => Idle.set(modelData[0], on)
          }
        }
      }
    }
    UiCard {
      width: col.width; height: 64
      Column {
        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
        spacing: 2
        UiLabel { text: "Getting back in"; font.pixelSize: 14 }
        UiLabel { dim: true; text: Idle.password ? "Type your password or touch the reader" : "Move the mouse or press a key" }
      }
      UiSegment {
        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
        options: ["No password", "Password"]
        current: Idle.password ? 1 : 0
        onPicked: i => Idle.set("password", i === 1)
      }
    }
    UiLabel { dim: true; text: "Fullscreen video holds these off. The idle screen also comes up on Super+L and before sleep." }
  }
}
