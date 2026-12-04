// Pins "Dockyard Subject <screen>" windows to their screen, below normal windows, out of every switcher.
function pin(w) {
    if (!w || String(w.caption).indexOf("Dockyard Subject ") !== 0) return;
    var name = String(w.caption).substring("Dockyard Subject ".length);
    var outs = workspace.screens;
    for (var i = 0; i < outs.length; i++) {
        if (outs[i].name === name) {
            var g = outs[i].geometry;
            w.frameGeometry = { x: g.x, y: g.y, width: g.width, height: g.height };
        }
    }
    w.noBorder = true;
    w.keepBelow = true;
    w.keepAbove = false;
    w.skipTaskbar = true;
    w.skipPager = true;
    w.skipSwitcher = true;
    w.desktops = [];
}
workspace.windowAdded.connect(pin);
var all = workspace.windowList();
for (var k = 0; k < all.length; k++) pin(all[k]);
