import QtQuick
import QtQuick.Controls as QQC2

// Segmented control with a sliding thumb. model: list of strings, or {t, i} for text plus icon.
// Breeze: flush button-coloured segments with dividers, the current one filled with the accent.
Rectangle {
    id: s
    property var model: []
    property int currentIndex: 0
    property bool stretch: false
    signal picked(int i)
    readonly property int pad: Theme.breeze ? 1 : 3
    readonly property int segRadius: Theme.breeze ? 3 : Theme.rCtl - 3
    implicitWidth: stretch ? 120 : row.implicitWidth + pad * 2
    implicitHeight: Theme.breeze ? 30 : 34
    radius: Theme.rCtl
    color: Theme.well
    border.width: 1
    border.color: Theme.wellRim
    Rectangle {
        id: thumb
        readonly property Item cur: rep.count > s.currentIndex && s.currentIndex >= 0 ? rep.itemAt(s.currentIndex) : null
        visible: cur !== null
        x: cur ? cur.x + s.pad : s.pad
        y: s.pad
        width: cur ? cur.width : 0
        height: s.height - s.pad * 2
        radius: s.segRadius
        color: Theme.breeze ? Theme.accent : Theme.raise
        border.width: Theme.breeze ? 0 : 1
        border.color: Theme.dark ? Theme.a("#ffffff", 0.06) : Theme.a("#000000", 0.08)
        Behavior on x { NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
    }
    Row {
        id: row
        x: s.pad
        y: s.pad
        Repeater {
            id: rep
            model: s.model
            delegate: QQC2.AbstractButton {
                id: seg
                required property int index
                required property var modelData
                readonly property string label: typeof modelData === "string" ? modelData : (modelData.t || "")
                readonly property string glyph: typeof modelData === "string" ? "" : (modelData.i || "")
                checked: s.currentIndex === index
                focusPolicy: Qt.TabFocus
                readonly property color fg: checked ? (Theme.breeze ? Theme.accentFg : Theme.ink) : Theme.ink2
                width: s.stretch
                    ? (s.width - s.pad * 2) / Math.max(1, rep.count)
                    : Math.max(label === "" ? 34 : 52, implicitContentWidth + (label === "" ? 16 : 26))
                height: s.height - s.pad * 2
                onClicked: s.picked(index)
                Accessible.name: label || (modelData.n || "")
                Tip { text: seg.label === "" ? (seg.modelData.n || "") : ""; shown: seg.hovered }
                contentItem: Item { implicitWidth: inner.implicitWidth; implicitHeight: inner.implicitHeight
                Row {
                    id: inner
                    anchors.centerIn: parent
                    spacing: 6
                    Ico {
                        visible: seg.glyph !== ""
                        name: seg.glyph
                        size: 15
                        color: seg.fg
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        visible: seg.label !== ""
                        text: seg.label
                        color: seg.fg
                        font.pixelSize: Theme.fsSmall
                        font.weight: seg.checked ? Font.DemiBold : Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                }
                background: Rectangle {
                    radius: s.segRadius
                    color: !seg.checked && seg.hovered ? (Theme.breeze ? Theme.bBtnHover : Theme.hover) : "transparent"
                    // Breeze divider on the right edge, hidden next to the filled segment.
                    Rectangle {
                        visible: Theme.breeze && seg.index < rep.count - 1
                            && !seg.checked && s.currentIndex !== seg.index + 1
                        anchors { right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: 5; bottomMargin: 5 }
                        width: 1
                        color: Theme.wellRim
                    }
                    FocusRing { shown: seg.visualFocus; round: s.segRadius }
                }
            }
        }
    }
}
