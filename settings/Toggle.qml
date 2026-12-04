import QtQuick
import QtQuick.Controls as QQC2

// On/off switch. The knob carries a tiny check when on.
QQC2.Switch {
    id: t
    focusPolicy: Qt.TabFocus
    implicitWidth: 42
    implicitHeight: 24
    padding: 0
    spacing: 0
    // Breeze: 40 x 22 with a visible 1 px border on the track and the knob, no check mark.
    readonly property bool flat: Theme.breeze
    indicator: Rectangle {
        width: t.flat ? 40 : 42
        height: t.flat ? 22 : 24
        radius: height / 2
        y: t.flat ? (t.height - height) / 2 : 0
        color: t.checked ? Theme.accent : Theme.track
        border.width: t.flat ? 1 : 0
        border.color: t.checked ? Theme.accent : (t.hovered && t.enabled ? Theme.accent : Theme.wellRim)
        opacity: t.enabled ? 1 : 0.45
        Behavior on color { ColorAnimation { duration: Theme.dur } }
        Rectangle {
            readonly property int knob: t.flat ? 16 : 18
            width: knob
            height: knob
            radius: knob / 2
            y: (parent.height - knob) / 2
            x: t.checked ? parent.width - knob - 3 : 3
            color: t.flat && !t.checked ? Theme.card : "#ffffff"
            border.width: t.flat && !t.checked ? 1 : 0
            border.color: Theme.wellRim
            Behavior on x { NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
            Ico {
                anchors.centerIn: parent
                visible: !t.flat
                name: "check"
                size: 12
                color: Theme.accent
                opacity: t.checked ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
        }
        FocusRing { shown: t.visualFocus; round: parent.radius }
    }
    contentItem: Item {}
}
