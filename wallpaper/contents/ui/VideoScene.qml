import QtQuick
import QtMultimedia

// Looping video scene. `running` pauses playback; `speed` scales the playback rate.
Item {
    id: root

    property url source
    property bool running: true
    property real speed: 1.0

    Rectangle { anchors.fill: parent; color: "black" }

    MediaPlayer {
        id: player
        source: root.source
        loops: MediaPlayer.Infinite
        videoOutput: out
        playbackRate: Math.max(0.1, root.speed)
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia && root.running) play()
    }
    onRunningChanged: running ? player.play() : player.pause()

    VideoOutput {
        id: out
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }
}
