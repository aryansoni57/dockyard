import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import "../components"
import "../components/accent"

// Brightness slider tile (website "Brightness"): sun icon and label with the percent
// on the right, a pill slider below. Talks to PowerDevil over D-Bus.
Tile {
    id: tile

    property bool active: true
    property real percent: 0
    property real max: 100

    readonly property real inner: height - padding * 2
    readonly property string bus: "qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl."

    implicitWidth: Math.round(height * 3.6)

    ShellRunner {
        id: shell
        onFinished: (cmd, out) => {
            if (cmd.indexOf("brightnessMax") < 0)
                return;
            const p = out.trim().split(/\s+/).map(Number);
            if (p.length < 2 || !(p[1] > 0))
                return;
            tile.max = p[1];
            if (!slider.pressed)
                tile.percent = Math.round(p[0] / p[1] * 100);
        }
    }

    Timer {
        interval: 3000
        repeat: true
        triggeredOnStart: true
        running: tile.active && tile.visible
        onTriggered: shell.run("sh -c 'echo $(" + tile.bus + "brightness) $(" + tile.bus + "brightnessMax)' # brightnessMax")
    }

    // Send at most one call per 80 ms while dragging.
    Timer {
        id: apply
        interval: 80
        onTriggered: shell.run(tile.bus + "setBrightness " + Math.round(slider.value / 100 * tile.max))
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: tile.padding
        anchors.leftMargin: tile.padding * 1.3
        anchors.rightMargin: tile.padding * 1.3
        spacing: tile.inner * 0.08

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.preferredWidth: tile.inner * 0.3
                Layout.preferredHeight: tile.inner * 0.3
                source: "video-display-brightness-symbolic"
                isMask: true
                color: Kirigami.Theme.textColor
            }
            PlasmaComponents.Label {
                text: i18n("Brightness")
                font.pixelSize: Math.max(8, tile.inner * 0.28)
                font.weight: Font.DemiBold
            }
            Item {
                Layout.fillWidth: true
            }
            PlasmaComponents.Label {
                text: Math.round(slider.value) + "%"
                font.pixelSize: Math.max(7, tile.inner * 0.22)
                font.features: { "tnum": 1 }
                opacity: 0.78
            }
        }

        QQC2.Slider {
            id: slider
            Layout.fillWidth: true
            Layout.preferredHeight: tile.inner * 0.34
            from: 1
            to: 100
            stepSize: 1
            value: tile.percent
            onMoved: {
                tile.percent = value;
                apply.restart();
            }

            background: Rectangle {
                x: slider.leftPadding
                y: slider.topPadding + slider.availableHeight / 2 - height / 2
                width: slider.availableWidth
                height: slider.availableHeight
                radius: height / 2
                color: Qt.alpha(Kirigami.Theme.textColor, 0.15)

                // Clipped at the knob's centre, so the fill's rounded end never shows past the knob.
                Item {
                    width: slider.handle.x - slider.leftPadding + slider.handle.width / 2
                    height: parent.height
                    clip: true
                    Rectangle {
                        width: parent.width + parent.height
                        height: parent.height
                        radius: height / 2
                        color: DockAccent.color
                    }
                }
            }
            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: slider.topPadding + slider.availableHeight / 2 - height / 2
                width: slider.availableHeight + 2
                height: width
                radius: width / 2
                color: "white"
                border.width: 1
                border.color: Qt.alpha("black", 0.15)
            }
        }
    }
}
