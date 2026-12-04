import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

// Ageo-style date: a huge gradient day number, the month over it, the time under a short rule and the
// weekday running up the left side. Colours, fonts, scale and 12/24 h are in the settings.
PlasmoidItem {
    id: root

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    readonly property var cfg: Plasmoid.configuration
    readonly property real s: Math.max(0.2, cfg.Scale / 100)
    property date now: new Date()

    Timer { interval: 1000; repeat: true; running: true; onTriggered: root.now = new Date() }

    // Fonts the skin uses; any missing one falls back to a bold sans.
    function face(name, fallback) { return Qt.fontFamilies().indexOf(name) >= 0 ? name : fallback; }
    readonly property string numeralFace: face(cfg.NumeralFont, "Sans Serif")
    readonly property string textFace: face(cfg.TextFont, "Sans Serif")

    fullRepresentation: Item {
        implicitWidth: 470 * root.s
        implicitHeight: 330 * root.s
        Layout.minimumWidth: 210
        Layout.minimumHeight: 235

        // Day number, faded in from the top like the skin's gradient.
        Item {
            id: numeral
            x: 50 * root.s; y: 0
            width: dayText.implicitWidth; height: dayText.implicitHeight
            Text {
                id: dayText
                visible: false
                layer.enabled: true
                text: Qt.formatDate(root.now, "dd")
                font.family: root.numeralFace
                font.pixelSize: 250 * root.s
                color: "black"
            }
            Rectangle {
                id: grad
                anchors.fill: parent
                visible: false
                layer.enabled: true
                gradient: Gradient {
                    GradientStop { position: 0.10; color: Qt.rgba(root.cfg.Accent.r, root.cfg.Accent.g, root.cfg.Accent.b, Math.max(0.004, root.cfg.TopAlpha / 100)) }
                    GradientStop { position: 0.90; color: Qt.rgba(root.cfg.Accent.r, root.cfg.Accent.g, root.cfg.Accent.b, root.cfg.BottomAlpha / 100) }
                }
            }
            MultiEffect {
                anchors.fill: parent
                source: grad
                maskEnabled: true
                maskSource: dayText
            }
        }

        Text {
            x: 145 * root.s; y: 120 * root.s
            text: root.cfg.MonthUpper ? Qt.formatDate(root.now, "MMMM").toUpperCase() : Qt.formatDate(root.now, "MMMM")
            font.family: root.textFace
            font.pixelSize: 56 * root.s
            color: root.cfg.TextColor
        }

        Text {
            id: clock
            visible: root.cfg.ShowTime
            x: 150 * root.s; y: 190 * root.s
            text: Qt.formatTime(root.now, root.cfg.Use24h ? "HH:mm" : "h:mm AP")
            font.family: root.textFace
            font.pixelSize: 21 * root.s
            color: root.cfg.TextColor
        }
        Rectangle {
            visible: root.cfg.ShowTime
            x: 150 * root.s; y: 228 * root.s
            width: 85 * root.s; height: Math.max(1, 1.5 * root.s)
            color: root.cfg.TextColor
        }

        Text {
            visible: root.cfg.ShowWeekday
            text: Qt.formatDate(root.now, "dddd").toUpperCase()
            font.family: root.textFace
            font.pixelSize: 16 * root.s
            font.letterSpacing: 7 * root.s
            color: root.cfg.TextColor
            // Rotated -90: the text's left end sits at the bottom, so place it by its rotated box.
            rotation: -90
            transformOrigin: Item.TopLeft
            x: 40 * root.s; y: 240 * root.s
        }
    }
}
