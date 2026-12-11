pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import "../components"
import "../components/accent"

// Audio popup: an Applications tab (one slider per playing stream) and a Devices tab
// (one slider per output, click a row to make it the default). Talks to PipeWire's
// pulse layer through pactl.
Item {
    id: panel

    property var applet
    readonly property real pad: Kirigami.Units.gridUnit

    property var streams: []
    property var sinks: []
    property string defaultSink: ""
    property int tab: 0

    implicitHeight: main.implicitHeight + pad * 2

    function avg(vol) {
        let sum = 0;
        let n = 0;
        for (const k in vol) {
            sum += parseInt(vol[k].value_percent);
            n++;
        }
        return n > 0 ? Math.round(sum / n) : 0;
    }

    function refresh() {
        shell.run("pactl -f json list sink-inputs");
        shell.run("pactl -f json list sinks");
        shell.run("pactl get-default-sink");
    }

    // Skip a poll result for a row the user is dragging, or it would jump back.
    property bool dragging: false

    ShellRunner {
        id: shell
        onFinished: (cmd, out) => {
            if (cmd === "pactl get-default-sink") {
                panel.defaultSink = out.trim();
                return;
            }
            if (panel.dragging)
                return;
            let list;
            try {
                list = JSON.parse(out);
            } catch (e) {
                return;
            }
            // Assigning a new array rebuilds every row, which kills a drag in progress.
            // Only assign when something changed.
            if (cmd.indexOf("sink-inputs") >= 0) {
                const next = list.map(s => ({
                    id: s.index,
                    name: s.properties["application.name"] || s.properties["media.name"] || i18n("Unknown"),
                    detail: s.properties["media.name"] || "",
                    icon: s.properties["application.icon_name"] || s.properties["application.name"] || "audio-volume-high",
                    percent: panel.avg(s.volume),
                    muted: s.mute
                }));
                if (JSON.stringify(next) !== JSON.stringify(panel.streams))
                    panel.streams = next;
            } else {
                const next = list.map(s => ({
                    name: s.name,
                    label: s.description,
                    percent: panel.avg(s.volume),
                    muted: s.mute
                }));
                if (JSON.stringify(next) !== JSON.stringify(panel.sinks))
                    panel.sinks = next;
            }
        }
    }

    Timer {
        interval: 1500
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: panel.refresh()
    }

    // Slider row shared by both tabs.
    component VolumeRow: ColumnLayout {
        id: row
        property string title
        property string subtitle
        property string iconName
        property real percent
        property bool muted
        property bool current: false
        property bool selectable: false
        signal changed(int value)
        signal muteToggled
        signal picked

        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
                source: row.iconName
                fallback: "audio-volume-high"

                MouseArea {
                    anchors.fill: parent
                    enabled: row.selectable
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: row.picked()
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: row.title
                    elide: Text.ElideRight
                    font.weight: Font.DemiBold
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: row.subtitle
                    elide: Text.ElideRight
                    opacity: 0.6
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                }
            }
            Rectangle {
                visible: row.selectable && row.current
                radius: height / 2
                color: Qt.alpha(DockAccent.color, 0.25)
                implicitWidth: tag.implicitWidth + Kirigami.Units.largeSpacing
                implicitHeight: tag.implicitHeight + 2
                PlasmaComponents.Label {
                    id: tag
                    anchors.centerIn: parent
                    text: i18n("Default")
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                }
            }
            PlasmaComponents.Label {
                text: row.muted ? i18n("Muted") : Math.round(slider.value) + "%"
                opacity: 0.75
                font.features: { "tnum": 1 }
            }
            PlasmaComponents.ToolButton {
                icon.name: row.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
                onClicked: row.muteToggled()
                QQC2.ToolTip.text: row.muted ? i18n("Unmute") : i18n("Mute")
                QQC2.ToolTip.visible: hovered
            }
        }

        QQC2.Slider {
            id: slider
            Layout.fillWidth: true
            // The custom background and handle give no implicit height, so without
            // this the hit area collapses to nothing and the slider ignores the mouse.
            Layout.preferredHeight: Math.round(Kirigami.Units.gridUnit * 1.2)
            from: 0
            to: 100
            stepSize: 1
            value: row.percent
            onPressedChanged: panel.dragging = pressed
            onMoved: row.changed(Math.round(value))

            background: Rectangle {
                x: slider.leftPadding
                y: slider.topPadding + slider.availableHeight / 2 - height / 2
                width: slider.availableWidth
                height: Math.round(Kirigami.Units.gridUnit * 0.5)
                radius: height / 2
                color: Qt.alpha(Kirigami.Theme.textColor, 0.15)

                Rectangle {
                    width: slider.handle.x - slider.leftPadding + slider.handle.width / 2
                    height: parent.height
                    radius: height / 2
                    color: DockAccent.color
                    opacity: row.muted ? 0.4 : 1
                }
            }
            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: slider.topPadding + slider.availableHeight / 2 - height / 2
                width: Math.round(Kirigami.Units.gridUnit * 0.9)
                height: width
                radius: width / 2
                color: "white"
                border.width: 1
                border.color: Qt.alpha("black", 0.15)
            }
        }
    }

    ColumnLayout {
        id: main
        anchors.fill: parent
        anchors.margins: panel.pad
        spacing: Kirigami.Units.largeSpacing

        // Tab switcher.
        RowLayout {
            id: header
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: [i18n("Applications"), i18n("Devices")]

                PlasmaComponents.ToolButton {
                    id: tabBtn
                    required property int index
                    required property string modelData
                    Layout.fillWidth: true
                    text: modelData
                    checkable: true
                    checked: panel.tab === index
                    onClicked: panel.tab = index
                }
            }
        }

        ColumnLayout {
            id: body
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.gridUnit

            // Applications.
            Repeater {
                model: panel.tab === 0 ? panel.streams : []

                VolumeRow {
                    id: appRow
                    required property var modelData
                    title: modelData.name
                    subtitle: modelData.detail !== modelData.name ? modelData.detail : ""
                    iconName: modelData.icon
                    percent: modelData.percent
                    muted: modelData.muted
                    onChanged: v => shell.run("pactl set-sink-input-volume " + modelData.id + " " + v + "%")
                    onMuteToggled: {
                        shell.run("pactl set-sink-input-mute " + modelData.id + " toggle");
                        panel.refresh();
                    }
                }
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing
                Layout.bottomMargin: Kirigami.Units.largeSpacing
                visible: panel.tab === 0 && panel.streams.length === 0
                text: i18n("Nothing is playing")
                horizontalAlignment: Text.AlignHCenter
                opacity: 0.6
            }

            // Devices.
            Repeater {
                model: panel.tab === 1 ? panel.sinks : []

                VolumeRow {
                    id: devRow
                    required property var modelData
                    title: modelData.label
                    iconName: "audio-speakers"
                    percent: modelData.percent
                    muted: modelData.muted
                    selectable: true
                    current: modelData.name === panel.defaultSink
                    onChanged: v => shell.run("pactl set-sink-volume " + modelData.name + " " + v + "%")
                    onMuteToggled: {
                        shell.run("pactl set-sink-mute " + modelData.name + " toggle");
                        panel.refresh();
                    }
                    onPicked: {
                        shell.run("pactl set-default-sink " + modelData.name);
                        panel.defaultSink = modelData.name;
                    }
                }
            }
        }
    }
}
