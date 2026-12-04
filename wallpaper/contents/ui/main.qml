import QtQuick
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
import "Types.js" as Types

WallpaperItem {
    id: root

    readonly property var info: Types.find(configuration.Type)
    readonly property color accentCol: configuration.Accent !== "" ? configuration.Accent : info.accent
    readonly property real densityVal: (configuration.Density >= 0 ? configuration.Density : info.density) / 100

    accentColor: info.liquid ? configuration.Flow1 : accentCol

    // True when a maximized or fullscreen window on this wallpaper's screen hides the wallpaper.
    property bool covered: false

    TaskManager.TasksModel {
        id: tasks
        filterByVirtualDesktop: true
        filterByActivity: true
        filterByScreen: false
        filterMinimized: true
        groupMode: TaskManager.TasksModel.GroupDisabled
    }
    Timer {
        interval: 1500
        repeat: true
        running: root.configuration.PauseBehind
        triggeredOnStart: true
        onTriggered: {
            const R = TaskManager.AbstractTasksModel;
            let hit = false;
            for (let i = 0; i < tasks.count && !hit; i++) {
                const ix = tasks.index(i, 0);
                if (tasks.data(ix, R.IsFullScreen) === true || tasks.data(ix, R.IsMaximized) === true) {
                    // Screen info is unreliable inside a wallpaper, so match by size: only a window
                    // about as big as this wallpaper's screen counts as covering it.
                    const g = tasks.data(ix, R.Geometry);
                    hit = g && g.width >= root.width * 0.9 && g.height >= root.height * 0.85;
                }
            }
            root.covered = hit;
        }
        onRunningChanged: if (!running) root.covered = false
    }

    // The chosen picture sits under every scene, so there is a wallpaper while a shader or video loads.
    Image {
        anchors.fill: parent
        visible: configuration.Picture !== ""
        source: configuration.Picture
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        mipmap: true
    }

    VideoScene {
        anchors.fill: parent
        visible: !!root.info.video
        source: root.info.video ? Qt.resolvedUrl(root.info.src) : ""
        speed: root.configuration.Speed / 100
        running: visible && root.visible && !root.covered
    }

    LiquidScene {
        anchors.fill: parent
        visible: !!root.info.liquid
        base: root.configuration.Base
        c1: root.configuration.Flow1
        c2: root.configuration.Flow2
        c3: root.configuration.Flow3
        animate: root.configuration.Animate && !root.covered
        speed: root.configuration.Speed / 100
    }

    LiveShader {
        anchors.fill: parent
        visible: !root.info.video && !root.info.liquid && !root.info.picture
        type: root.info.id
        accent: root.accentCol
        density: root.densityVal
        speed: root.configuration.Speed / 100
        fps: root.configuration.FpsCap
        running: root.visible && !root.covered && !root.info.video && !root.info.liquid && !root.info.picture
        stillTime: 8
    }
}
