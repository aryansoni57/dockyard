import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.kquickcontrols as KQuickControls

KCM.SimpleKCM {
    id: page

    property double cfg_Latitude
    property double cfg_LatitudeDefault
    property double cfg_Longitude
    property double cfg_LongitudeDefault
    property string cfg_LocationName
    property string cfg_LocationNameDefault
    property alias cfg_Fahrenheit: fahr.checked
    property bool cfg_FahrenheitDefault
    property color cfg_TextColor
    property color cfg_TextColorDefault
    property alias cfg_Font: fontField.text
    property string cfg_FontDefault
    property alias cfg_Scale: scaleSlider.value
    property int cfg_ScaleDefault
    property alias cfg_ShowHighLow: hl.checked
    property bool cfg_ShowHighLowDefault
    property alias cfg_LowTonight: lowT.checked
    property bool cfg_LowTonightDefault
    property alias cfg_ShowLocation: loc.checked
    property bool cfg_ShowLocationDefault

    property var results: []
    property string status

    function getJson(url, onDone) {
        const x = new XMLHttpRequest();
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return;
            try { onDone(JSON.parse(x.responseText)); } catch (e) { page.status = i18n("Could not reach the service."); }
        };
        x.open("GET", url);
        x.send();
    }
    function search() {
        getJson("https://geocoding-api.open-meteo.com/v1/search?count=6&name=" + encodeURIComponent(city.text.trim()), d => {
            page.results = d.results || [];
            page.status = page.results.length === 0 ? i18n("No city called “%1”", city.text.trim()) : "";
        });
    }

    Kirigami.FormLayout {
        QQC2.Label {
            Kirigami.FormData.label: i18n("Location:")
            text: page.cfg_LocationName !== "" ? page.cfg_LocationName : i18n("None set")
        }
        Kirigami.SearchField {
            id: city
            placeholderText: i18n("Search for a city, then press Enter")
            autoAccept: false
            Keys.onReturnPressed: event => { event.accepted = true; if (text.trim() !== "") page.search(); }
            Keys.onEnterPressed: event => { event.accepted = true; if (text.trim() !== "") page.search(); }
        }
        QQC2.Label { visible: page.status !== ""; text: page.status; opacity: 0.7 }
        Repeater {
            model: page.results
            QQC2.Button {
                required property var modelData
                text: modelData.name + (modelData.admin1 ? ", " + modelData.admin1 : "") + (modelData.country ? ", " + modelData.country : "")
                onClicked: {
                    page.cfg_Latitude = modelData.latitude;
                    page.cfg_Longitude = modelData.longitude;
                    page.cfg_LocationName = modelData.name + (modelData.country ? ", " + modelData.country : "");
                    page.results = [];
                }
            }
        }
        QQC2.CheckBox { id: fahr; Kirigami.FormData.label: i18n("Units:"); text: i18n("Fahrenheit") }
        KQuickControls.ColorButton { Kirigami.FormData.label: i18n("Text colour:"); color: cfg_TextColor; onColorChanged: cfg_TextColor = color; dialogTitle: i18n("Text colour") }
        QQC2.TextField { id: fontField; Kirigami.FormData.label: i18n("Font:"); placeholderText: i18n("System default") }
        RowLayout {
            Kirigami.FormData.label: i18n("Size:")
            QQC2.Slider { id: scaleSlider; from: 40; to: 250; stepSize: 5; Layout.preferredWidth: Kirigami.Units.gridUnit * 12 }
            QQC2.Label { text: scaleSlider.value + "%" }
        }
        QQC2.CheckBox { id: hl; Kirigami.FormData.label: i18n("Show:"); text: i18n("High and low") }
        QQC2.CheckBox { id: lowT; text: i18n("Say “Low Tonight” instead of high | low") }
        QQC2.CheckBox { id: loc; text: i18n("Location name") }
    }
}
