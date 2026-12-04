import QtQuick

// 2 px accent ring drawn 3 px outside its parent, for keyboard focus (Breeze: 2 px out, plain accent).
Rectangle {
    property bool shown: false
    property real round: 10
    readonly property int gap: Theme.breeze ? 2 : 3
    anchors.fill: parent
    anchors.margins: -gap
    radius: round + gap
    color: "transparent"
    border.width: 2
    border.color: Theme.breeze ? Theme.accent : Theme.accentInk
    visible: shown
    z: 10
}
