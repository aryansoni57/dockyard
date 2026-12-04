import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

// Small clean weather: icon, big temperature, condition and today's high | low.
// Data: Open-Meteo (no API key), refreshed every 15 minutes.
PlasmoidItem {
    id: root

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    readonly property var cfg: Plasmoid.configuration
    readonly property real s: Math.max(0.2, cfg.Scale / 100)
    readonly property bool hasLocation: cfg.Latitude !== 0 || cfg.Longitude !== 0
    readonly property string face: cfg.Font !== "" && Qt.fontFamilies().indexOf(cfg.Font) >= 0 ? cfg.Font : Kirigami.Theme.defaultFont.family

    property bool loaded: false
    property real temp: 0
    property real hi: 0
    property real lo: 0
    property int code: 0
    property bool day: true

    // WMO weather code -> condition text and breeze icon name.
    function cond(c) {
        if (c === 0) return [i18n("Clear"), day ? "weather-clear" : "weather-clear-night"];
        if (c === 1) return [i18n("Mostly clear"), day ? "weather-few-clouds" : "weather-few-clouds-night"];
        if (c === 2) return [i18n("Partly cloudy"), day ? "weather-clouds" : "weather-clouds-night"];
        if (c === 3) return [i18n("Overcast"), "weather-many-clouds"];
        if (c === 45 || c === 48) return [i18n("Fog"), "weather-mist"];
        if (c >= 51 && c <= 57) return [i18n("Drizzle"), "weather-showers-scattered"];
        if (c >= 61 && c <= 67) return [i18n("Rain"), "weather-showers"];
        if (c >= 71 && c <= 77) return [i18n("Snow"), "weather-snow"];
        if (c >= 80 && c <= 82) return [i18n("Showers"), "weather-showers"];
        if (c === 85 || c === 86) return [i18n("Snow showers"), "weather-snow-scattered"];
        if (c >= 95) return [i18n("Thunderstorm"), "weather-storm"];
        return [i18n("Unknown"), "weather-none-available"];
    }
    readonly property var now: cond(code)

    function refresh() {
        if (!hasLocation) return;
        const u = "https://api.open-meteo.com/v1/forecast?latitude=" + cfg.Latitude + "&longitude=" + cfg.Longitude
            + "&current=temperature_2m,weather_code,is_day&daily=temperature_2m_max,temperature_2m_min"
            + "&forecast_days=1&timezone=auto&temperature_unit=" + (cfg.Fahrenheit ? "fahrenheit" : "celsius");
        const x = new XMLHttpRequest();
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || x.status !== 200) return;
            try {
                const d = JSON.parse(x.responseText);
                root.temp = d.current.temperature_2m;
                root.code = d.current.weather_code;
                root.day = d.current.is_day === 1;
                root.hi = d.daily.temperature_2m_max[0];
                root.lo = d.daily.temperature_2m_min[0];
                root.loaded = true;
            } catch (e) { }
        };
        x.open("GET", u);
        x.send();
    }
    Timer { interval: 900000; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.refresh() }
    Connections {
        target: root.cfg
        function onLatitudeChanged() { root.refresh() }
        function onLongitudeChanged() { root.refresh() }
        function onFahrenheitChanged() { root.refresh() }
    }

    fullRepresentation: RowLayout {
        spacing: 16 * root.s
        Layout.minimumWidth: 160
        Layout.minimumHeight: 60

        Kirigami.Icon {
            visible: root.loaded
            source: root.now[1]
            isMask: true
            color: root.cfg.TextColor
            Layout.preferredWidth: 72 * root.s
            Layout.preferredHeight: 72 * root.s
        }
        Text {
            visible: root.loaded
            text: Math.round(root.temp) + "°"
            font.family: root.face
            font.weight: Font.Bold
            font.pixelSize: 64 * root.s
            color: root.cfg.TextColor
        }
        ColumnLayout {
            visible: root.loaded
            spacing: 0
            Text {
                text: root.now[0]
                font.family: root.face
                font.weight: Font.Bold
                font.pixelSize: 24 * root.s
                color: root.cfg.TextColor
            }
            Text {
                visible: root.cfg.ShowHighLow
                text: root.cfg.LowTonight ? i18n("Low Tonight %1°", Math.round(root.lo)) : Math.round(root.hi) + "° | " + Math.round(root.lo) + "°"
                font.family: root.face
                font.pixelSize: 18 * root.s
                color: root.cfg.TextColor
                opacity: 0.8
            }
            Text {
                visible: root.cfg.ShowLocation && root.cfg.LocationName !== ""
                text: root.cfg.LocationName
                font.family: root.face
                font.pixelSize: 14 * root.s
                color: root.cfg.TextColor
                opacity: 0.6
            }
        }
        Text {
            visible: !root.loaded
            text: root.hasLocation ? i18n("Loading weather…") : i18n("Right-click, Configure, then pick a city")
            font.pixelSize: 16 * root.s
            color: root.cfg.TextColor
            opacity: 0.8
        }
    }
}
