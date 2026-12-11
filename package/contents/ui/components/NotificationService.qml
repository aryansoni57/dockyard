pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrolsaddons as KQCAddons
import org.kde.notificationmanager as NotificationManager
import "accent"

// Notification server for setups with no stock Notifications applet (the dock replaces
// the panel that held it). Plasma only owns org.freedesktop.Notifications while a
// Notifications model exists in plasmashell; creating one here registers the server.
// Shows toast popups near the dock and keeps the history the Notifications tile reads.
Item {
    id: service

    // Popups off still keeps the server and history, so apps never lose notifications.
    property bool popupsEnabled: true
    // Accent for the unread dot and buttons.
    property color accent: DockAccent.color
    // Raises the window of a desktop entry, or starts the app (set by the dock).
    property var appActivator: null
    function openApp(entry) { return service.appActivator ? service.appActivator(entry) : false; }

    readonly property alias settings: notifSettings
    readonly property alias history: historyModel
    // True when another program (dunst, mako, another shell) owns the D-Bus name.
    readonly property bool serverValid: NotificationManager.Server.valid
    readonly property int unreadCount: historyModel.unreadNotificationsCount
    readonly property int count: historyModel.count

    // File copies and other KDE jobs, from their own model (the history skips jobs).
    readonly property alias jobs: jobsModel
    // Rows in the jobs model, finished ones included until they are swept away.
    readonly property int jobCount: jobsModel.count
    // Jobs still running or paused. The dock pill follows this one.
    property int activeJobCount: 0
    // Average progress of the running jobs, 0..100.
    readonly property int jobsPercent: jobsModel.jobsPercentage
    // App icon and title of the first live job, for the dock pill.
    property string jobIcon: ""
    property string jobTitle: ""
    property string jobDesktopEntry: ""
    // Where the first job puts its files (the folder of a copy), "" when it has none.
    property string jobDestUrl: ""
    // True when every job in the model has ended: the pill stays up for a while, saying so.
    property bool jobsDone: false
    // Plain copy of every job row, rebuilt when the model signals. The jobs popup reads this,
    // never the live model: reading roles while delegates are created crashed plasmashell
    // (libnotificationmanager Job::summary on a stale row) after bursts of short jobs.
    property var jobsSnapshot: []

    // Never call jobsModel.data(idx, JobDetailsRole) from JS. That role holds the Job itself, a
    // QObject with no parent, and QML takes ownership of any QObject an invokable returns (inside
    // a QVariant too). The garbage collector then deletes the Job while JobsModel still lists it,
    // and the next read of that row segfaults plasmashell: Job::expired() when the next job is
    // inserted, QObjectWrapper::create() in a refresh, Job::desktopEntry() on exit.
    // Delegate roles are not adopted, so each row's Job is reached through this Instantiator,
    // and only inside the synchronous refresh, copied to plain values.
    Instantiator {
        id: jobRefs
        model: jobsModel
        delegate: QtObject {
            required property var notificationId
            required property var jobDetails
        }
    }
    function detailsOf(idx) {
        const o = jobRefs.objectAt(idx.row);
        if (!o || o.notificationId !== jobsModel.data(idx, NotificationManager.Notifications.IdRole))
            return null;
        const d = o.jobDetails;
        if (!d)
            return null;
        const u = v => v ? v.toString() : "";
        return {
            destUrl: u(d.destUrl), effectiveDestUrl: u(d.effectiveDestUrl), descriptionUrl: u(d.descriptionUrl),
            error: d.error || 0, errorText: String(d.errorText || ""),
            speed: d.speed, processedBytes: d.processedBytes, totalBytes: d.totalBytes,
            processedFiles: d.processedFiles, totalFiles: d.totalFiles,
            processedItems: d.processedItems, totalItems: d.totalItems,
            descriptionLabel1: d.descriptionLabel1, descriptionValue1: d.descriptionValue1,
            descriptionLabel2: d.descriptionLabel2, descriptionValue2: d.descriptionValue2
        };
    }

    // Destination folder a job reports, as a URL string, or "".
    function destOf(idx) {
        const det = detailsOf(idx);
        return det ? (det.effectiveDestUrl || det.destUrl) : "";
    }

    // True while the pill's right-click menu is open, so the sweep cannot remove its job.
    property bool holdSweep: false

    // What the pill's menu acts on: the first running job, else the first finished one.
    // A plain snapshot, so it stays valid when the model changes under an open menu.
    function pillJob() {
        const N = NotificationManager.Notifications;
        let pick = -1;
        for (let i = 0; i < jobsModel.count; ++i) {
            const state = jobsModel.data(jobsModel.index(i, 0), N.JobStateRole);
            if (state !== N.JobStateStopped) {
                pick = i;
                break;
            }
            if (pick < 0)
                pick = i;
        }
        if (pick < 0)
            return null;
        const idx = jobsModel.index(pick, 0);
        const det = detailsOf(idx);
        const stringOf = u => u ? String(u) : "";
        const dest = det ? stringOf(det.destUrl) : "";
        const urls = jobsModel.data(idx, N.UrlsRole) || [];
        const files = det ? det.totalFiles : 0;
        // The received file itself: the first url that is not just the destination folder.
        let file = "";
        if (files <= 1) {
            const cands = [urls.length > 0 ? stringOf(urls[0]) : "", det ? stringOf(det.descriptionUrl) : "",
                           det ? stringOf(det.effectiveDestUrl) : ""];
            for (const c of cands) {
                if (c.startsWith("file:") && c.replace(/\/$/, "") !== dest.replace(/\/$/, "")) {
                    file = c;
                    break;
                }
            }
        }
        let folder = dest;
        if (folder === "" && file !== "")
            folder = file.substring(0, file.lastIndexOf("/"));
        const state = jobsModel.data(idx, N.JobStateRole);
        return {
            id: jobsModel.data(idx, N.IdRole),
            title: String(jobsModel.data(idx, N.SummaryRole) || jobsModel.data(idx, N.ApplicationNameRole) || ""),
            entry: String(jobsModel.data(idx, N.DesktopEntryRole) || ""),
            stopped: state === N.JobStateStopped,
            suspended: state === N.JobStateSuspended,
            killable: !!jobsModel.data(idx, N.KillableRole),
            suspendable: !!jobsModel.data(idx, N.SuspendableRole),
            error: det ? (det.error || 0) : 0,
            errorText: det ? String(det.errorText || "") : "",
            file: file,
            folder: folder
        };
    }
    // Row of a job by id, -1 when it is gone. Rows move, so a menu action finds it again here.
    function rowOfId(id) {
        for (let i = 0; i < jobsModel.count; ++i) {
            if (jobsModel.data(jobsModel.index(i, 0), NotificationManager.Notifications.IdRole) === id)
                return i;
        }
        return -1;
    }
    // what: "kill", "suspend", "resume" or "close".
    function jobAction(id, what) {
        const row = rowOfId(id);
        if (row < 0)
            return;
        const idx = jobsModel.index(row, 0);
        if (what === "kill")
            jobsModel.killJob(idx);
        else if (what === "suspend")
            jobsModel.suspendJob(idx);
        else if (what === "resume")
            jobsModel.resumeJob(idx);
        else
            jobsModel.close(idx);
    }

    function snapshotOf(idx) {
        const N = NotificationManager.Notifications;
        const d = detailsOf(idx);
        const num = v => Number(v) || 0;
        const str = v => v === undefined || v === null ? "" : String(v);
        const dest = d ? (d.effectiveDestUrl || d.destUrl) : "";
        return {
            id: jobsModel.data(idx, N.IdRole),
            jobState: jobsModel.data(idx, N.JobStateRole),
            summary: str(jobsModel.data(idx, N.SummaryRole)),
            applicationName: str(jobsModel.data(idx, N.ApplicationNameRole)),
            applicationIconName: str(jobsModel.data(idx, N.ApplicationIconNameRole)),
            desktopEntry: str(jobsModel.data(idx, N.DesktopEntryRole)),
            percentage: num(jobsModel.data(idx, N.PercentageRole)),
            killable: !!jobsModel.data(idx, N.KillableRole),
            suspendable: !!jobsModel.data(idx, N.SuspendableRole),
            dest: dest || "",
            speed: d ? num(d.speed) : 0,
            processedBytes: d ? num(d.processedBytes) : 0,
            totalBytes: d ? num(d.totalBytes) : 0,
            processedFiles: d ? num(d.processedFiles) : 0,
            totalFiles: d ? num(d.totalFiles) : 0,
            processedItems: d ? num(d.processedItems) : 0,
            totalItems: d ? num(d.totalItems) : 0,
            label1: d ? str(d.descriptionLabel1) : "",
            value1: d ? str(d.descriptionValue1) : "",
            label2: d ? str(d.descriptionLabel2) : "",
            value2: d ? str(d.descriptionValue2) : ""
        };
    }
    // Progress updates arrive many times a second (KDE Connect receives); coalesce them so
    // the model is read at most a few times a second. Every read wraps a JobDetails object.
    function scheduleRefresh() {
        if (!refreshTimer.running)
            refreshTimer.start();
    }
    Timer {
        id: refreshTimer
        interval: 300
        onTriggered: service.refreshJobs()
    }
    // Sizes, speed and time left change without the model signalling, so poll while a job runs.
    Timer {
        interval: 1000
        repeat: true
        running: service.activeJobCount > 0
        onTriggered: service.refreshJobs()
    }
    function refreshJobs() {
        const N = NotificationManager.Notifications;
        let active = 0;
        let finished = 0;
        let icon = "";
        let title = "";
        let entry = "";
        let dest = "";
        // Fall back to the first finished job when none is running, so the pill keeps its look.
        let fallbackIdx = null;
        const snap = [];
        for (let i = 0; i < jobsModel.count; ++i) {
            const idx = jobsModel.index(i, 0);
            const sn = snapshotOf(idx);
            snap.push(sn);
            if (jobsModel.data(idx, N.JobStateRole) === N.JobStateStopped) {
                ++finished;
                if (fallbackIdx === null)
                    fallbackIdx = idx;
                continue;
            }
            if (active === 0) {
                icon = String(jobsModel.data(idx, N.ApplicationIconNameRole) || "") || "document-save";
                title = String(jobsModel.data(idx, N.SummaryRole) || jobsModel.data(idx, N.ApplicationNameRole) || "");
                entry = String(jobsModel.data(idx, N.DesktopEntryRole) || "");
                dest = sn.dest;
            }
            ++active;
        }
        if (active === 0 && fallbackIdx !== null) {
            icon = String(jobsModel.data(fallbackIdx, N.ApplicationIconNameRole) || "") || "document-save";
            title = String(jobsModel.data(fallbackIdx, N.SummaryRole) || jobsModel.data(fallbackIdx, N.ApplicationNameRole) || "");
            entry = String(jobsModel.data(fallbackIdx, N.DesktopEntryRole) || "");
            dest = snap.length > fallbackIdx.row ? snap[fallbackIdx.row].dest : "";
        }
        jobsSnapshot = snap;
        activeJobCount = active;
        jobsDone = active === 0 && finished > 0;
        jobIcon = icon;
        jobTitle = title;
        jobDesktopEntry = entry;
        jobDestUrl = dest;
        // A finished job stays in the model until somebody closes it. Leave it up long
        // enough to click through to the app, then close it so nothing piles up.
        // Not restarted on each update, so a busy model cannot postpone it forever.
        if (finished > 0 && !sweepJobs.running)
            sweepJobs.start();
    }
    function sweepFinishedJobs() {
        const N = NotificationManager.Notifications;
        // Ids first, then close each by a fresh row: a close changes the rows under a loop.
        const ids = [];
        for (let i = 0; i < jobsModel.count; ++i) {
            const idx = jobsModel.index(i, 0);
            if (jobsModel.data(idx, N.JobStateRole) === N.JobStateStopped)
                ids.push(jobsModel.data(idx, N.IdRole));
        }
        for (const id of ids)
            service.jobAction(id, "close");
    }
    Timer {
        id: sweepJobs
        interval: 15000
        onTriggered: {
            if (service.holdSweep)
                restart();
            else
                service.sweepFinishedJobs();
        }
    }
    Component.onCompleted: refreshJobs()
    Connections {
        target: jobsModel
        function onCountChanged() { service.scheduleRefresh(); }
        function onDataChanged() { service.scheduleRefresh(); }
        function onModelReset() { service.scheduleRefresh(); }
    }

    property date clock: new Date()
    readonly property bool inhibitedByTime: notifSettings.notificationsInhibitedUntil !== undefined
        && !isNaN(notifSettings.notificationsInhibitedUntil) && notifSettings.notificationsInhibitedUntil > clock
    readonly property bool inhibited: inhibitedByTime || notifSettings.notificationsInhibitedByApplication
        || (notifSettings.inhibitNotificationsWhenScreensMirrored && notifSettings.screensMirrored)
        || (notifSettings.inhibitNotificationsWhenFullscreen && notifSettings.fullscreenFocused)

    // Do Not Disturb until a given time; Plasma ends it by itself then.
    function doNotDisturbUntil(date) {
        notifSettings.notificationsInhibitedUntil = date;
        notifSettings.save();
        clock = new Date();
    }
    function setDoNotDisturb(on) {
        if (on) {
            const d = new Date();
            d.setFullYear(d.getFullYear() + 1);
            notifSettings.notificationsInhibitedUntil = d;
        } else {
            notifSettings.notificationsInhibitedUntil = undefined;
            notifSettings.revokeApplicationInhibitions();
        }
        notifSettings.save();
        clock = new Date();
    }

    // Opening the history counts as reading everything in it.
    function markAllRead() {
        historyModel.lastRead = new Date();
    }
    function clearAll() {
        historyModel.clear(NotificationManager.Notifications.ClearExpired);
        // Unexpired ones still on screen go too.
        for (let i = historyModel.count - 1; i >= 0; --i) {
            const idx = historyModel.index(i, 0);
            if (historyModel.data(idx, NotificationManager.Notifications.ClosableRole))
                historyModel.close(idx);
        }
    }

    Timer {
        // Re-check a timed Do Not Disturb once a minute while one is set.
        running: notifSettings.notificationsInhibitedUntil !== undefined
        interval: 60000
        repeat: true
        onTriggered: service.clock = new Date()
    }

    NotificationManager.Settings {
        id: notifSettings
        live: true
    }

    // The server marks notifications that arrive during Do Not Disturb, so they skip popups later.
    Binding {
        target: NotificationManager.Server
        property: "inhibited"
        value: service.inhibited
        restoreMode: Binding.RestoreNone
    }

    NotificationManager.Notifications {
        id: historyModel
        showExpired: true
        showDismissed: true
        showJobs: false
        showNotifications: true
        sortMode: NotificationManager.Notifications.SortByDate
        sortOrder: Qt.DescendingOrder
        groupMode: NotificationManager.Notifications.GroupDisabled
        blacklistedDesktopEntries: notifSettings.historyBlacklistedApplications
        blacklistedNotifyRcNames: notifSettings.historyBlacklistedServices
        urgencies: notifSettings.lowPriorityHistory
            ? NotificationManager.Notifications.LowUrgency | NotificationManager.Notifications.NormalUrgency | NotificationManager.Notifications.CriticalUrgency
            : NotificationManager.Notifications.NormalUrgency | NotificationManager.Notifications.CriticalUrgency
    }

    // Jobs only, as Plasma's own notification applet reads them.
    NotificationManager.Notifications {
        id: jobsModel
        // Jobs only expire when expire() is called, which nothing here does; sweepFinishedJobs()
        // closes finished ones. (The Job::expired() crash came from detailsOf, see above.)
        showExpired: true
        showDismissed: true
        showJobs: true
        showNotifications: false
        sortMode: NotificationManager.Notifications.SortByTypeAndUrgency
        sortOrder: Qt.DescendingOrder
        groupMode: NotificationManager.Notifications.GroupDisabled
    }

    NotificationManager.Notifications {
        id: popupModel
        limit: 3
        showExpired: false
        showDismissed: false
        showJobs: false
        showNotifications: true
        showAddedDuringInhibition: false
        sortMode: NotificationManager.Notifications.SortByTypeAndUrgency
        sortOrder: Qt.DescendingOrder
        groupMode: NotificationManager.Notifications.GroupDisabled
        blacklistedDesktopEntries: notifSettings.popupBlacklistedApplications
        blacklistedNotifyRcNames: notifSettings.popupBlacklistedServices
        whitelistedDesktopEntries: service.inhibited ? notifSettings.doNotDisturbPopupWhitelistedApplications : []
        whitelistedNotifyRcNames: service.inhibited ? notifSettings.doNotDisturbPopupWhitelistedServices : []
        urgencies: {
            const N = NotificationManager.Notifications;
            if (service.inhibited)
                return notifSettings.criticalPopupsInDoNotDisturbMode ? N.CriticalUrgency : 0;
            return notifSettings.lowPriorityPopups
                ? N.LowUrgency | N.NormalUrgency | N.CriticalUrgency
                : N.NormalUrgency | N.CriticalUrgency;
        }
    }

    // The model's count does not always notify, so a binding on it can miss a toast;
    // follow the row signals as well.
    property int popupCount: 0
    function syncPopupCount() { service.popupCount = popupModel.rowCount(); }
    Connections {
        target: popupModel
        function onCountChanged() { service.syncPopupCount(); }
        function onRowsInserted() { service.syncPopupCount(); }
        function onRowsRemoved() { service.syncPopupCount(); }
        function onModelReset() { service.syncPopupCount(); }
        function onLayoutChanged() { service.syncPopupCount(); }
    }
    // Toasts stack in one window at the screen corner on the dock's side.
    PlasmaCore.Dialog {
        id: toastWindow

        readonly property rect screen: Plasmoid.containment.screenGeometry
        readonly property rect avail: Plasmoid.containment.availableScreenRect
        readonly property bool dockOnTop: Plasmoid.location === PlasmaCore.Types.TopEdge
        readonly property int gap: Kirigami.Units.largeSpacing

        type: PlasmaCore.Dialog.Notification
        flags: Qt.WindowDoesNotAcceptFocus
        location: PlasmaCore.Types.Floating
        hideOnWindowDeactivate: false
        backgroundHints: PlasmaCore.Dialog.StandardBackground
        visible: service.popupsEnabled && service.popupCount > 0

        // Placed from the content size, not the window's own width/height: those follow the
        // position back through the compositor and can ping-pong.
        readonly property real fullWidth: mainItem.width + margins.left + margins.right
        readonly property real fullHeight: mainItem.height + margins.top + margins.bottom
        x: screen.x + avail.x + avail.width - fullWidth - gap
        y: dockOnTop ? screen.y + avail.y + gap
            : screen.y + avail.y + avail.height - fullHeight - gap

        mainItem: Item {
            width: Kirigami.Units.gridUnit * 20
            // Layouts only settle once the window shows, so start from a minimum
            // height: Plasma refuses to show an empty (zero-height) dialog.
            height: Math.max(stack.implicitHeight, Kirigami.Units.gridUnit * 3)
            Kirigami.Theme.highlightColor: service.accent

            ColumnLayout {
                id: stack
                width: parent.width
                spacing: 0

                Repeater {
                    model: popupModel
                    delegate: ColumnLayout {
                        id: toastRow
                        required property var model
                        required property int index
                        Layout.fillWidth: true
                        spacing: 0

                        Kirigami.Separator {
                            Layout.fillWidth: true
                            visible: toastRow.index > 0
                            opacity: 0.5
                        }
                        NotificationCard {
                            Layout.fillWidth: true
                            model: toastRow.model
                            notifications: popupModel
                            row: toastRow.index
                            popup: true
                            topInset: toastRow.index === 0 ? toastWindow.margins.top : 0
                            accent: service.accent
                            openApp: entry => service.openApp(entry)
                            defaultTimeout: notifSettings.popupTimeout
                        }
                    }
                }
            }
        }
    }
}
