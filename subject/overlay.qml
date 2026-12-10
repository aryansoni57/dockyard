import QtQuick
import QtQuick.Window
import QtQuick.Effects
import QtQml
import QtCore
import org.kde.plasma.plasma5support as Plasma5Support

// Draws the subject cutout made by contents/scripts/extract-subject.py in front of the desktop
// widgets. Plasma keeps desktop widgets from overlapping and always draws them over the wallpaper,
// so the cutout lives in its own click-through window, one per screen. The KWin script in kwin/
// keeps those windows above the desktop but below every normal window, sized to their screen.
// Each screen shows the cutout of its own wallpaper, and only while that wallpaper is the Picture type.
QtObject {
    id: root

    readonly property string dataDir: StandardPaths.writableLocation(StandardPaths.GenericDataLocation).toString() + "/dockyard/subjects"
    readonly property string rcFile: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation).toString() + "/plasma-org.kde.plasma.desktop-appletsrc"
    property var index: ({})
    property bool editing: false
    // Live widget rectangles per Plasma screen, read from plasmashell. The config file only catches up
    // with a move several seconds later, so after edit mode ends we ask plasmashell directly.
    property var liveRects: ({})
    property string liveJson: ""
    function askWidgets() {
        widgetSrc.connectSource("qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'var m={};var ds=desktops();for(var i=0;i<ds.length;i++){var a=[];var ws=ds[i].widgets();for(var j=0;j<ws.length;j++){var g=ws[j].geometry;a.push([g.x,g.y,g.width,g.height]);}m[ds[i].screen]=a;}var ps=panels();for(var k=0;k<ps.length;k++){var p=ps[k];if(p.hiding!=\"none\")continue;var key=\"res\"+p.screen;var r=m[key]||[0,0,0,0];var t=p.height+(p.floating?16:0);var ix=[\"top\",\"bottom\",\"left\",\"right\"].indexOf(p.location);if(ix>=0)r[ix]+=t;m[key]=r;}print(JSON.stringify(m))' # " + Date.now());
    }
    property Plasma5Support.DataSource widgetSrc: Plasma5Support.DataSource {
        engine: "executable"
        connectedSources: []
        onNewData: (src, data) => {
            disconnectSource(src);
            const j = (data["stdout"] || "").trim();
            if (j === root.liveJson) return;  // unchanged: do not repaint the probe
            root.liveJson = j;
            try { root.liveRects = JSON.parse(j); } catch (e) { }
        }
    }
    property Timer settle: Timer { interval: 1500; onTriggered: root.askWidgets() }
    property string rcText: ""

    function read(url, cb) {
        const x = new XMLHttpRequest();
        x.onreadystatechange = () => { if (x.readyState === XMLHttpRequest.DONE) cb(x.status === 0 || x.status === 200 ? x.responseText : ""); };
        x.open("GET", url);
        x.send();
    }

    // Plasma's screen number per connector name, asked from plasmashell (Qt's screen order differs from Plasma's).
    property var plasmaScreen: ({})
    function askScreens() {
        for (const sc of Qt.application.screens)
            ids.connectSource("qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'print(screenForConnector(\"" + sc.name + "\"))' # " + sc.name);
    }
    property Plasma5Support.DataSource ids: Plasma5Support.DataSource {
        engine: "executable"
        connectedSources: []
        onNewData: (src, data) => {
            disconnectSource(src);
            const n = parseInt((data["stdout"] || "").trim());
            if (!isNaN(n)) { const m = Object.assign({}, root.plasmaScreen); m[src.substring(src.lastIndexOf("# ") + 2)] = n; root.plasmaScreen = m; }
        }
    }

    // Picture= of the Dockyard Live wallpaper on Plasma screen `screen`, if that desktop uses the Picture type.
    function wallpaperPicture(rc, screen) {
        const mine = {};
        const parts = rc.split(/\n(?=\[)/);
        for (const sec of parts) {
            const h = sec.match(/^\[Containments\]\[(\d+)\]\n/);
            if (!h) continue;
            const ls = sec.match(/^lastScreen=(-?\d+)$/m);
            if (ls && parseInt(ls[1]) === screen && /^wallpaperplugin=dev\.aryan\.dockyard\.live$/m.test(sec)) mine[h[1]] = true;
        }
        for (const sec of parts) {
            const h = sec.match(/^\[Containments\]\[(\d+)\]\[Wallpaper\]\[dev\.aryan\.dockyard\.live\]\[General\]/);
            if (!h || !mine[h[1]] || !/^Type=picture$/m.test(sec)) continue;
            const m = sec.match(/^Picture=(.+)$/m);
            if (m) return m[1].trim();
        }
        return "";
    }

    // Widget rectangles on Plasma screen `screen`, in that screen's logical pixels, from the containment's
    // ItemGeometries-<W>x<H> entry (Applet-<id>:x,y,w,h,rotation;...).
    function widgetRects(rc, screen, w, h) {
        const parts = rc.split(/\n(?=\[)/);
        for (const sec of parts) {
            const hd = sec.match(/^\[Containments\]\[(\d+)\]\n/);
            if (!hd) continue;
            const ls = sec.match(/^lastScreen=(-?\d+)$/m);
            if (!ls || parseInt(ls[1]) !== screen) continue;
            if (!/^wallpaperplugin=dev\.aryan\.dockyard\.live$/m.test(sec)) continue;
            const g = sec.match(new RegExp("^ItemGeometries-" + w + "x" + h + "=(.*)$", "m")) || sec.match(/^ItemGeometriesHorizontal=(.*)$/m);
            if (!g) return [];
            const out = [];
            for (const it of g[1].split(";")) {
                const m = it.match(/^Applet-\d+:(-?[\d.]+),(-?[\d.]+),([\d.]+),([\d.]+)/);
                if (m) out.push({ x: +m[1], y: +m[2], w: +m[3], h: +m[4] });
            }
            return out;
        }
        return [];
    }

    // Desktop icon cells on Plasma screen `screen`, from the folder view's saved grid ("positions").
    // Icons always sit above the cutout, so each cell becomes a hole. The cell size follows Plasma's
    // folder view: width = smallIcon * (2 * labelWidth + 4), stretched to fill the screen width evenly,
    // and height = height left by panels / rows-per-column stored with the positions.
    function iconRects(rc, screen, w, h, res) {
        const parts = rc.split(/\n(?=\[)/);
        let cid = "";
        for (const sec of parts) {
            const hd = sec.match(/^\[Containments\]\[(\d+)\]\n/);
            if (!hd) continue;
            const ls = sec.match(/^lastScreen=(-?\d+)$/m);
            if (ls && parseInt(ls[1]) === screen && /^plugin=org\.kde\.plasma\.folder$/m.test(sec)) { cid = hd[1]; break; }
        }
        if (cid === "") return [];
        const gen = parts.find(sec => sec.startsWith("[Containments][" + cid + "][General]\n"));
        if (!gen) return [];
        const pm = gen.match(/^positions=(.*)$/m);
        if (!pm) return [];
        let pos;
        try { pos = JSON.parse(pm[1]); } catch (e) { return []; }
        const lr = gen.match(/^lastResolution=(\S+)$/m);
        const list = pos[w + "x" + h] || (lr ? pos[lr[1]] : null);
        if (!list || list.length < 2) return [];
        const rows = parseInt(list[1]);
        if (!(rows > 0)) return [];
        const lw = gen.match(/^labelWidth=(\d+)$/m);
        const minW = 16 * ((lw ? parseInt(lw[1]) : 1) * 2 + 4);
        // Space panels keep for themselves: [top, bottom, left, right].
        const rv = res || [0, 0, 0, 0];
        const vw = w - rv[2] - rv[3], vh = h - rv[0] - rv[1];
        const cellW = vw / Math.max(1, Math.floor(vw / minW));
        const cellH = vh / rows;
        const rightAligned = /^alignment=1$/m.test(gen);
        const pad = 4;
        const out = [];
        for (let i = 2; i + 2 < list.length; i += 3) {
            const col = parseInt(list[i + 1]), row = parseInt(list[i + 2]);
            if (isNaN(col) || isNaN(row)) continue;
            const x = rightAligned ? w - rv[3] - (col + 1) * cellW : rv[2] + col * cellW;
            out.push({ x: x - pad, y: rv[0] + row * cellH - pad, w: cellW + 2 * pad, h: cellH + 2 * pad });
        }
        return out;
    }

    // The cutout to draw on this screen: the one cut from that screen's own wallpaper picture.
    // Hidden while Plasma is in edit mode so the widget handles and toolbars stay reachable.
    function cutoutFor(screen) {
        if (editing || rcText === "") return "";
        const pic = decodeURIComponent(wallpaperPicture(rcText, screen).replace(/^file:\/\//, ""));
        const e = pic !== "" ? index[pic] : null;
        return e && e.subject ? "file://" + e.subject : "";
    }

    // plasmashell's PID. When it changes (plasmashell restarted) every answer cached from the old
    // process is dropped and asked again, so the cutouts come back without restarting this overlay.
    property string shellPid: ""
    property Plasma5Support.DataSource pidSrc: Plasma5Support.DataSource {
        engine: "executable"
        connectedSources: []
        onNewData: (src, data) => {
            disconnectSource(src);
            const m = (data["stdout"] || "").match(/^PID=(\d+)/m);
            if (!m) return;  // plasmashell not on the bus yet: keep what we have
            if (root.shellPid !== "" && root.shellPid !== m[1]) {
                root.plasmaScreen = ({});
                root.liveRects = ({});
                root.liveJson = "";
                root.askScreens();
                root.askWidgets();
                settle.restart();
            }
            root.shellPid = m[1];
        }
    }

    function refresh() {
        pidSrc.connectSource("busctl --user status org.kde.plasmashell # " + Date.now());
        askScreens();
        read(dataDir + "/index.json", txt => {
            let c = {};
            try { c = JSON.parse(txt); } catch (e) { }
            root.index = c;
            read(rcFile, rc => { root.rcText = rc; });
        });
    }

    property Plasma5Support.DataSource editSrc: Plasma5Support.DataSource {
        engine: "executable"
        connectedSources: []
        onNewData: (src, data) => {
            disconnectSource(src);
            const now = (data["stdout"] || "").trim() === "true";
            if (root.editing && !now) { root.askWidgets(); settle.restart(); }  // edit mode just ended: widgets may have moved
            root.editing = now;
        }
    }
    property Timer editPoll: Timer {
        interval: 1000; repeat: true; running: true
        // Widgets can also be dragged without global edit mode (press and hold), so their rectangles are
        // re-read every second; the probe only repaints when they actually changed.
        onTriggered: { editSrc.connectSource("qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.editMode # " + Date.now()); root.askWidgets(); }
    }

    property Timer poll: Timer { interval: 4000; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.refresh() }
    Component.onCompleted: askWidgets()

    property Instantiator windows: Instantiator {
        model: Qt.application.screens
        delegate: Window {
            id: win
            required property var modelData
            readonly property string cutout: root.plasmaScreen[modelData.name] === undefined ? "" : root.cutoutFor(root.plasmaScreen[modelData.name])
            screen: modelData
            title: "Dockyard Subject " + modelData.name
            x: modelData.virtualX; y: modelData.virtualY
            width: modelData.width; height: modelData.height
            color: "transparent"
            visible: cutout !== ""
            flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus | Qt.WindowStaysOnBottomHint

            readonly property int plasmaId: root.plasmaScreen[modelData.name] === undefined ? -1 : root.plasmaScreen[modelData.name]
            readonly property var rects: plasmaId < 0 ? [] : root.liveRects[plasmaId] !== undefined
                ? root.liveRects[plasmaId].map(a => ({ x: a[0], y: a[1], w: a[2], h: a[3] }))
                : (root.rcText === "" ? [] : root.widgetRects(root.rcText, plasmaId, modelData.width, modelData.height))
            // Widgets with more than HIDE_SHARE of their area under the cutout are drawn above it: the cutout gets a hole there.
            property var holes: []
            readonly property var iconHoles: plasmaId < 0 || root.rcText === "" ? []
                : root.iconRects(root.rcText, plasmaId, modelData.width, modelData.height, root.liveRects["res" + plasmaId])
            readonly property real hideShare: 0.4

            // Measure how much of each widget the cutout covers, on a quarter-size copy.
            Canvas {
                id: probe
                visible: false
                width: Math.max(1, Math.round(win.width / 4)); height: Math.max(1, Math.round(win.height / 4))
                property string loaded: ""
                onImageLoaded: requestPaint()
                onPaint: {
                    if (win.cutout === "" || !isImageLoaded(win.cutout)) { win.holes = []; return; }
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const k = 0.25;
                    // Image.PreserveAspectCrop: scale to cover, centred.
                    const iw = win.imgW, ih = win.imgH;
                    if (iw <= 0 || ih <= 0) return;
                    const sc = Math.max(win.width / iw, win.height / ih) * k;
                    ctx.drawImage(win.cutout, (width - iw * sc) / 2, (height - ih * sc) / 2, iw * sc, ih * sc);
                    const found = [];
                    for (const r of win.rects) {
                        const x0 = Math.max(0, Math.floor(r.x * k)), y0 = Math.max(0, Math.floor(r.y * k));
                        const x1 = Math.min(width, Math.ceil((r.x + r.w) * k)), y1 = Math.min(height, Math.ceil((r.y + r.h) * k));
                        if (x1 <= x0 || y1 <= y0) continue;
                        const d = ctx.getImageData(x0, y0, x1 - x0, y1 - y0).data;
                        let n = 0;
                        for (let i = 3; i < d.length; i += 4) if (d[i] > 128) n++;
                        if (n / ((x1 - x0) * (y1 - y0)) > win.hideShare) found.push(r);
                    }
                    win.holes = found;
                }
            }
            property real imgW: 0
            property real imgH: 0
            onCutoutChanged: if (cutout !== "") { probe.loadImage(cutout); }
            onRectsChanged: probe.requestPaint()

            Image {
                id: img
                anchors.fill: parent
                source: cutout
                visible: false
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                mipmap: true
                onStatusChanged: if (status === Image.Ready) { win.imgW = sourceSize.width; win.imgH = sourceSize.height; probe.requestPaint(); }
            }
            Item {
                id: holeMask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                Repeater {
                    model: win.holes.concat(win.iconHoles)
                    Rectangle { required property var modelData; x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h; color: "black" }
                }
            }
            MultiEffect {
                anchors.fill: parent
                source: img
                maskEnabled: true
                maskSource: holeMask
                maskInverted: true
            }
        }
    }
}
