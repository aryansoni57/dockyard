import QtQuick

// Dockyard boot splash. Accent rings expand from the logo and repeat until the session is up.
Rectangle {
    id: root
    property int stage: 0
    readonly property color accent: "#0A84FF"
    readonly property color ink: "#ffffff"
    color: "#16161a"

    Repeater {
        model: 3
        Rectangle {
            id: ring
            required property int index
            // Animate the size, not the scale: the 2px border stays crisp instead of growing to 7px.
            property real d: 48
            anchors.centerIn: parent
            width: d
            height: d
            radius: d / 2
            color: "transparent"
            antialiasing: true
            border.width: 2
            border.color: root.accent
            opacity: 0

            SequentialAnimation {
                running: true
                loops: Animation.Infinite
                PauseAnimation { duration: 300 + ring.index * 350 }
                ParallelAnimation {
                    NumberAnimation { target: ring; property: "d"; from: 48; to: 408; duration: 2200; easing.type: Easing.OutQuart }
                    SequentialAnimation {
                        NumberAnimation { target: ring; property: "opacity"; from: 0; to: 0.7; duration: 500; easing.type: Easing.OutSine }
                        NumberAnimation { target: ring; property: "opacity"; to: 0; duration: 1700; easing.type: Easing.InOutSine }
                    }
                }
                PauseAnimation { duration: 300 + (2 - ring.index) * 350 }
            }
        }
    }

    Canvas {
        id: logo
        anchors.centerIn: parent
        width: 64
        height: 64
        opacity: 0
        antialiasing: true
        onPaint: {
            var c = getContext("2d");
            c.reset();
            c.scale(width / 24, height / 24);
            c.fillStyle = root.ink;
            c.beginPath();
            c.moveTo(2.2, 19.5); c.lineTo(8.32, 9.46); c.lineTo(13.41, 17.9);
            c.lineTo(17.4, 17.9); c.lineTo(18.4, 19.5); c.closePath();
            c.fill();
            c.strokeStyle = root.ink;
            c.lineWidth = 1.2;
            c.lineJoin = "round";
            c.beginPath();
            c.moveTo(5.7, 3.2); c.lineTo(21.8, 3.2); c.lineTo(13.8, 16.4); c.closePath();
            c.stroke();
        }
        NumberAnimation on opacity { from: 0; to: 1; duration: 1200; easing.type: Easing.OutQuint }
    }
}
