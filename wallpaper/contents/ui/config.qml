import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Dialogs
import org.kde.kquickcontrols as KQuickControls
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support
import "Types.js" as Types

ColumnLayout {
    id: root

    property string cfg_Type
    property int cfg_Speed
    property int cfg_Density
    property string cfg_Accent
    property string cfg_Picture
    property string cfg_PictureDefault
    property int cfg_FpsCap
    property bool cfg_PauseBehind
    property color cfg_Base
    property color cfg_Flow1
    property color cfg_Flow2
    property color cfg_Flow3
    property bool cfg_Animate
    property color cfg_BaseDefault
    property color cfg_Flow1Default
    property color cfg_Flow2Default
    property color cfg_Flow3Default
    property bool cfg_AnimateDefault
    // Plasma also passes the *Default / *Changed companions; declare so it stays quiet.
    property string cfg_TypeDefault
    property int cfg_SpeedDefault
    property int cfg_DensityDefault
    property string cfg_AccentDefault
    property int cfg_FpsCapDefault
    property bool cfg_PauseBehindDefault

    readonly property var cur: Types.find(cfg_Type)
    readonly property color accentNow: cfg_Accent !== "" ? cfg_Accent : cur.accent
    readonly property int densityNow: cfg_Density >= 0 ? cfg_Density : cur.density
    readonly property var liquidPresets: [
        { name: i18n("Dockyard"), c: ["#0b1020", "#0A84FF", "#5E5CE6", "#64D2FF"] },
        { name: i18n("AvdanOS"), c: ["#4a0f6e", "#ff2d6a", "#a01780", "#ff6f91"] },
        { name: i18n("Classic"), c: ["#dfe6ff", "#9db4ff", "#d9b8ff", "#ffffff"] },
        { name: i18n("Pastel"), c: ["#ffe8ee", "#ffb199", "#ff8fa8", "#ffd9c2"] },
        { name: i18n("Neon"), c: ["#07021a", "#7b2cff", "#ff2d95", "#00e5ff"] },
        { name: i18n("Organic"), c: ["#04170f", "#2e9e5b", "#0b6b5a", "#a5d6a7"] },
        { name: i18n("Pro"), c: ["#080911", "#1a237e", "#7c4dff", "#00e5ff"] },
        { name: i18n("Dynamic"), c: ["#120a22", "#ff7a1a", "#7c4dff", "#2dd4ff"] },
        { name: i18n("Basic"), c: ["#d6f3ff", "#7fd8ff", "#00bcd4", "#ffffff"] },
        { name: i18n("Vapor"), c: ["#0c0d14", "#d49b72", "#6a4fc0", "#e8d7ff"] }
    ]
    function sameCol(a, b) { return String(a).toLowerCase() === b.toLowerCase(); }
    function liquidMatch() {
        for (let i = 0; i < liquidPresets.length; i++) {
            const c = liquidPresets[i].c;
            if (sameCol(cfg_Base, c[0]) && sameCol(cfg_Flow1, c[1]) && sameCol(cfg_Flow2, c[2]) && sameCol(cfg_Flow3, c[3])) return i;
        }
        return liquidPresets.length;
    }
    readonly property var presets: ["#3ddc97", "#7cc4ff", "#ff3cac", "#ffb35c", "#ff5a36", "#c79bff", "#ffb7c5", "#e8c37a"]

    // Subject cutout: pick a picture, then extract-subject.py (RMBG-1.4) cuts the subject out
    // into ~/.local/share/dockyard/subjects. The Dockyard Subject widget draws that cutout over the widgets.
    property bool busy: false
    property string status: ""
    readonly property string script: Qt.resolvedUrl("../scripts/extract-subject.py").toString().replace("file://", "")
    function q(t) { return "'" + String(t).replace(/'/g, "'\\''") + "'"; }
    function cutOut(url) {
        const path = decodeURIComponent(String(url).replace("file://", ""));
        busy = true;
        status = i18n("Cutting out the subject… the first run downloads the models (about 1 GB) and can take a minute.");
        runner.connectSource("env PATH=\"$HOME/.local/bin:$PATH\" uv run --quiet --python 3.12 " + q(script) + " --pick " + q(path));
    }

    Plasma5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: (src, data) => {
            disconnectSource(src);
            root.busy = false;
            const lines = (data["stdout"] || "").trim().split("\n");
            let res = null;
            try { res = JSON.parse(lines[lines.length - 1]); } catch (e) { }
            if (!res || !res.ok) {
                const err = (data["stderr"] || "").trim().split("\n").filter(l => l.indexOf("%|") < 0).slice(-2).join(" ");
                root.status = i18n("Cutout failed: %1", err || i18n("is uv installed?"));
            } else if (res.subject) {
                root.status = i18n("Subject found. Add the Dockyard Subject widget to the desktop to show it in front of your widgets.");
            } else {
                root.status = i18n("No clear subject in this picture (%1). It stays a plain wallpaper.", res.reasons && res.reasons.length ? res.reasons[0] : "");
            }
        }
    }

    FileDialog {
        id: picDlg
        title: i18n("Choose a picture")
        nameFilters: [i18n("Images (*.png *.jpg *.jpeg *.webp *.bmp)")]
        onAccepted: { root.cfg_Picture = selectedFile.toString(); root.cutOut(selectedFile); }
    }

    spacing: Kirigami.Units.largeSpacing

    GridLayout {
        Layout.fillWidth: true
        columns: Math.max(2, Math.floor(root.width / 190))
        columnSpacing: Kirigami.Units.largeSpacing
        rowSpacing: Kirigami.Units.largeSpacing

        Repeater {
            model: Types.list
            delegate: QQC2.AbstractButton {
                id: card
                required property var modelData
                required property int index
                readonly property bool sel: root.cfg_Type === modelData.id
                Layout.fillWidth: true
                Layout.preferredHeight: width * 0.62
                Layout.minimumWidth: 140
                onClicked: {
                    root.cfg_Type = modelData.id; root.cfg_Density = -1; root.cfg_Accent = "";
                    if (modelData.picture && root.cfg_Picture === "") picDlg.open();
                }
                hoverEnabled: true

                background: Rectangle {
                    radius: Kirigami.Units.cornerRadius
                    color: "transparent"
                    border.width: card.sel ? 3 : 1
                    border.color: card.sel ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.2)
                }
                contentItem: Item {
                    Item {
                        anchors.fill: parent
                        anchors.margins: card.sel ? 3 : 1
                        clip: true
                        Rectangle {
                            anchors.fill: parent
                            visible: !!card.modelData.picture
                            color: Qt.rgba(0.1, 0.12, 0.18, 1)
                            Image {
                                anchors.fill: parent
                                source: card.modelData.picture ? root.cfg_Picture : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                width: Kirigami.Units.iconSizes.large; height: width
                                visible: root.cfg_Picture === ""
                                source: "folder-pictures-symbolic"
                                color: "white"
                            }
                        }
                        Image {
                            anchors.fill: parent
                            visible: !!card.modelData.video
                            source: card.modelData.video ? Qt.resolvedUrl(card.modelData.poster) : ""
                            fillMode: Image.PreserveAspectCrop
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: !!card.modelData.liquid
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: root.cfg_Base }
                                GradientStop { position: 0.4; color: root.cfg_Flow1 }
                                GradientStop { position: 0.7; color: root.cfg_Flow2 }
                                GradientStop { position: 1.0; color: root.cfg_Flow3 }
                            }
                        }
                        LiveShader {
                            anchors.fill: parent
                            visible: !card.modelData.video && !card.modelData.liquid && !card.modelData.picture
                            type: card.modelData.id
                            accent: card.sel ? root.accentNow : card.modelData.accent
                            density: card.sel ? root.densityNow / 100 : card.modelData.density / 100
                            speed: card.sel ? Math.max(.2, root.cfg_Speed / 100) : 1
                            fps: 20
                            seed: card.index * 3
                            running: visible && (card.hovered || card.sel)
                            stillTime: 6 + card.index
                        }
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: label.implicitHeight + Kirigami.Units.smallSpacing * 2
                            color: Qt.rgba(0, 0, 0, 0.55)
                            QQC2.Label {
                                id: label
                                anchors.centerIn: parent
                                text: card.modelData.name
                                color: "white"
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }
        }
    }

    QQC2.Label {
        Layout.fillWidth: true
        text: root.cur.desc
        wrapMode: Text.Wrap
        opacity: 0.75
    }

    Kirigami.FormLayout {
        Layout.fillWidth: true

        QQC2.ComboBox {
            id: lpreset
            visible: !!root.cur.liquid
            Kirigami.FormData.label: i18n("Colour preset:")
            model: root.liquidPresets.map(p => p.name).concat([i18n("Custom")])
            currentIndex: root.liquidMatch()
            onActivated: index => {
                if (index >= root.liquidPresets.length) return;
                const c = root.liquidPresets[index].c;
                root.cfg_Base = c[0]; root.cfg_Flow1 = c[1]; root.cfg_Flow2 = c[2]; root.cfg_Flow3 = c[3];
            }
        }
        KQuickControls.ColorButton { visible: !!root.cur.liquid; Kirigami.FormData.label: i18n("Base:"); dialogTitle: i18n("Base colour"); color: root.cfg_Base; onColorChanged: { root.cfg_Base = color; lpreset.currentIndex = root.liquidMatch() } }
        KQuickControls.ColorButton { visible: !!root.cur.liquid; Kirigami.FormData.label: i18n("Flow 1:"); dialogTitle: i18n("Flow colour 1"); color: root.cfg_Flow1; onColorChanged: { root.cfg_Flow1 = color; lpreset.currentIndex = root.liquidMatch() } }
        KQuickControls.ColorButton { visible: !!root.cur.liquid; Kirigami.FormData.label: i18n("Flow 2:"); dialogTitle: i18n("Flow colour 2"); color: root.cfg_Flow2; onColorChanged: { root.cfg_Flow2 = color; lpreset.currentIndex = root.liquidMatch() } }
        KQuickControls.ColorButton { visible: !!root.cur.liquid; Kirigami.FormData.label: i18n("Flow 3:"); dialogTitle: i18n("Flow colour 3"); color: root.cfg_Flow3; onColorChanged: { root.cfg_Flow3 = color; lpreset.currentIndex = root.liquidMatch() } }
        QQC2.CheckBox {
            visible: !!root.cur.liquid
            Kirigami.FormData.label: i18n("Motion:")
            text: i18n("Animate")
            checked: root.cfg_Animate
            onToggled: root.cfg_Animate = checked
        }
        RowLayout {
            visible: !root.cur.picture
            Kirigami.FormData.label: i18n("Speed:")
            QQC2.Slider { id: speedS; from: 10; to: 300; stepSize: 5; value: root.cfg_Speed; onMoved: root.cfg_Speed = value; Layout.preferredWidth: Kirigami.Units.gridUnit * 14 }
            QQC2.Label { text: (root.cfg_Speed / 100).toFixed(2) + "×"; Layout.preferredWidth: Kirigami.Units.gridUnit * 3 }
        }
        RowLayout {
            visible: !root.cur.video && !root.cur.liquid && !root.cur.picture
            Kirigami.FormData.label: root.cur.label + ":"
            QQC2.Slider { from: 0; to: 100; stepSize: 1; value: root.densityNow; onMoved: root.cfg_Density = value; Layout.preferredWidth: Kirigami.Units.gridUnit * 14 }
            QQC2.Label { text: root.densityNow + "%"; Layout.preferredWidth: Kirigami.Units.gridUnit * 3 }
        }
        RowLayout {
            visible: !root.cur.video && !root.cur.liquid && !root.cur.picture
            Kirigami.FormData.label: i18n("Accent:")
            spacing: Kirigami.Units.smallSpacing
            Rectangle {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 1.6; Layout.preferredHeight: Kirigami.Units.gridUnit * 1.6; radius: height / 2
                color: root.cur.accent
                border.width: root.cfg_Accent === "" ? 3 : 1
                border.color: root.cfg_Accent === "" ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.2)
                QQC2.ToolTip.text: i18n("Default for this wallpaper"); QQC2.ToolTip.visible: dm.containsMouse
                MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; onClicked: root.cfg_Accent = "" }
            }
            Repeater {
                model: root.presets
                Rectangle {
                    required property string modelData
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 1.6; Layout.preferredHeight: Kirigami.Units.gridUnit * 1.6; radius: height / 2
                    color: modelData
                    border.width: root.cfg_Accent.toLowerCase() === modelData ? 3 : 1
                    border.color: root.cfg_Accent.toLowerCase() === modelData ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.2)
                    MouseArea { anchors.fill: parent; onClicked: root.cfg_Accent = modelData }
                }
            }
            QQC2.Button { text: i18n("Custom…"); onClicked: dlg.open() }
        }
        ColumnLayout {
            visible: !!root.cur.picture
            Kirigami.FormData.label: i18n("Picture:")
            spacing: Kirigami.Units.smallSpacing
            RowLayout {
                QQC2.Button {
                    icon.name: "folder-pictures-symbolic"
                    text: root.cfg_Picture === "" ? i18n("Choose picture…") : i18n("Change picture…")
                    enabled: !root.busy
                    onClicked: picDlg.open()
                }
                QQC2.BusyIndicator { running: root.busy; visible: root.busy; Layout.preferredHeight: Kirigami.Units.iconSizes.medium; Layout.preferredWidth: height }
            }
            QQC2.Label {
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 28
                visible: text !== ""
                text: root.status
                wrapMode: Text.Wrap
                opacity: 0.8
            }
        }
        QQC2.ComboBox {
            visible: !root.cur.picture
            Kirigami.FormData.label: i18n("Frame rate limit:")
            model: [{ t: i18n("24 fps"), v: 24 }, { t: i18n("30 fps"), v: 30 }, { t: i18n("60 fps"), v: 60 }, { t: i18n("Display refresh rate"), v: 0 }]
            textRole: "t"
            currentIndex: { for (let i = 0; i < model.length; i++) if (model[i].v === root.cfg_FpsCap) return i; return 1; }
            onActivated: root.cfg_FpsCap = model[currentIndex].v
        }
        QQC2.CheckBox {
            visible: !root.cur.picture
            Kirigami.FormData.label: i18n("Power:")
            text: i18n("Pause behind maximized and full-screen windows")
            checked: root.cfg_PauseBehind
            onToggled: root.cfg_PauseBehind = checked
        }
    }

    ColorDialog {
        id: dlg
        selectedColor: root.accentNow
        onAccepted: root.cfg_Accent = selectedColor.toString().substring(0, 7)
    }
}
