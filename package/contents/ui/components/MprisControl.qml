import QtQuick

// Sends play/pause/next/previous straight to a player over D-Bus.
// Plasma's PlayerContainer drops PlayPause(), Next() and Previous() while its cached
// CanPlay/CanPause/CanGoNext/CanGoPrevious are false. Spotify never signals changes to those,
// so a container made while Spotify was still starting stays stuck and the buttons do nothing.
// The player itself is the only reliable judge, so it is asked directly.
ShellRunner {
    // True when the tile should offer a control at all. The Can* flags can be stale (see above),
    // so canControl is the only one trusted.
    function controllable(player) {
        return !!player && player.canControl;
    }

    // method: PlayPause, Play, Pause, Next, Previous or Stop.
    function send(player, method) {
        if (!player)
            return;
        // PlayerContainer's objectName is the bus name after "org.mpris.MediaPlayer2.".
        const bus = String(player.objectName || "");
        if (!/^[A-Za-z0-9_.-]+$/.test(bus)) {
            player[method]();
            return;
        }
        run("busctl --user call org.mpris.MediaPlayer2." + bus
            + " /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player " + method + " # " + Date.now());
    }
}
