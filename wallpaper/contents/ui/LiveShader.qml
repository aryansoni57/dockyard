import QtQuick

// One animated scene. `running` drives the clock; `fps` caps how often it redraws.
Item {
    id: root

    property string type: "aurora"
    property color accent: "#3ddc97"
    property real density: 0.5      // 0..1
    property real speed: 1.0
    property int fps: 30            // 0 = every frame (vsync)
    property bool running: true
    property real seed: 0           // start offset in seconds, so previews differ
    property real stillTime: 8      // frame shown while not running

    property real clock: seed + stillTime
    property real _last: 0

    FrameAnimation {
        id: vsync
        running: root.running && root.fps <= 0 && root.visible
        onTriggered: root.clock += frameTime * root.speed
    }
    Timer {
        interval: Math.max(8, 1000 / Math.max(1, root.fps))
        repeat: true
        running: root.running && root.fps > 0 && root.visible
        onRunningChanged: root._last = Date.now()
        onTriggered: {
            var now = Date.now();
            root.clock += Math.min(0.25, (now - root._last) / 1000) * root.speed;
            root._last = now;
        }
    }

    ShaderEffect {
        anchors.fill: parent
        property color accent: root.accent
        property size res: Qt.size(Math.max(1, root.width * Screen.devicePixelRatio), Math.max(1, root.height * Screen.devicePixelRatio))
        property real time: root.clock
        property real density: root.density
        property variant glyphs: glyphSource
        fragmentShader: (root.type === "singularity" || root.type === "liquid" || root.type === "picture") ? "" : Qt.resolvedUrl("../shaders/" + root.type + ".frag.qsb")
    }

    // Glyph atlas for the code rain: 8x8 cells of 64px.
    Item {
        id: atlas
        width: 512; height: 512
        visible: root.type === "matrix"
        readonly property string chars: "ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜ0123456789:.=*+<>\"|-"
        Grid {
            columns: 8
            Repeater {
                model: 64
                Item {
                    width: 64; height: 64
                    Text {
                        anchors.centerIn: parent
                        text: atlas.chars.charAt(index)
                        color: "white"
                        font.pixelSize: 46
                        font.family: "Noto Sans Mono CJK JP"
                    }
                }
            }
        }
    }
    ShaderEffectSource {
        id: glyphSource
        sourceItem: atlas
        hideSource: true
        live: false
        smooth: true
        textureSize: Qt.size(512, 512)
        Component.onCompleted: scheduleUpdate()
    }
    Connections {
        target: root
        function onTypeChanged() { glyphSource.scheduleUpdate(); }
    }
}
