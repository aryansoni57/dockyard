import QtQuick
import QtQuick.Controls as QQC2

// Slider: 6 px track, accent fill, white knob that grows while dragged.
QQC2.Slider {
    id: s
    implicitWidth: 220
    implicitHeight: 28
    padding: 0
    leftPadding: 9
    rightPadding: 9
    focusPolicy: Qt.TabFocus
    // Breeze: 4 px track and a 16 px button-coloured knob with a border that turns blue on hover.
    readonly property bool flat: Theme.breeze
    readonly property int trackH: flat ? 4 : 6
    background: Rectangle {
        x: s.leftPadding
        y: s.topPadding + s.availableHeight / 2 - s.trackH / 2
        width: s.availableWidth
        height: s.trackH
        radius: s.trackH / 2
        color: Theme.track
        opacity: s.enabled ? 1 : 0.45
        Rectangle {
            width: Math.max(s.trackH, s.visualPosition * parent.width)
            height: parent.height
            radius: parent.radius
            color: Theme.accent
        }
    }
    handle: Rectangle {
        readonly property int knob: s.flat ? 16 : 18
        x: s.leftPadding + s.visualPosition * s.availableWidth - width / 2
        y: s.topPadding + s.availableHeight / 2 - height / 2
        width: knob
        height: knob
        radius: knob / 2
        color: s.flat ? Theme.well : "#ffffff"
        border.width: 1
        border.color: {
            if (s.flat) return s.hovered || s.pressed ? Theme.accent : Theme.wellRim;
            return Theme.dark ? "transparent" : Theme.a("#000000", 0.12);
        }
        scale: s.pressed && Theme.motion && !s.flat ? 1.15 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast } }
        Rectangle {
            visible: !s.flat
            anchors.centerIn: parent
            width: 6
            height: 6
            radius: 3
            color: Theme.accent
            opacity: s.pressed ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        }
        FocusRing { shown: s.visualFocus; round: parent.radius }
    }
}
