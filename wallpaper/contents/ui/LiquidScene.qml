import QtQuick

// Flowing liquid: warped noise blended between a base and three flow colours.
Item {
    id: root

    property color base: "#0b1020"
    property color c1: "#0A84FF"
    property color c2: "#5E5CE6"
    property color c3: "#64D2FF"
    property bool animate: true
    property real speed: 1.0

    property real t: 12

    // Time runs over a day-long range so the loop never visibly restarts.
    NumberAnimation on t {
        running: root.animate && root.visible
        from: 12; to: 12 + 86400; duration: 86400 * 1000 / Math.max(0.1, root.speed)
        loops: Animation.Infinite
    }

    ShaderEffect {
        anchors.fill: parent
        property vector2d res: Qt.vector2d(width, height)
        property real t: root.t
        property color base: root.base
        property color c1: root.c1
        property color c2: root.c2
        property color c3: root.c3

        // Render at 0.4x and upscale: softer and about 6x cheaper.
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(2, Math.round(width * 0.4)), Math.max(2, Math.round(height * 0.4)))

        fragmentShader: Qt.resolvedUrl("../shaders/liquid-flow.frag.qsb")
    }
}
