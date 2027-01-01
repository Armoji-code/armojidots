// 󰅶 = staying awake (idle screen off) · 󰒲 = idle screen on (Idle.qml)
import QtQuick

Chip {
  icon: true
  text: Idle.saverOn ? "󰒲" : "󰅶"
  fg: Idle.saverOn ? Theme.fg : Theme.col("idleOn", "accent")
  tip: "Idle: " + (Idle.saverOn ? "on" : "off")
  onClicked: Idle.set("saverOn", !Idle.saverOn)
}
