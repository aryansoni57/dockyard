import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.kquickcontrols as KQuickControls

KCM.SimpleKCM {
    property color cfg_Accent
    property color cfg_AccentDefault
    property color cfg_TextColor
    property color cfg_TextColorDefault
    property alias cfg_NumeralFont: numeralField.text
    property string cfg_NumeralFontDefault
    property alias cfg_TextFont: textField.text
    property string cfg_TextFontDefault
    property alias cfg_TopAlpha: topA.value
    property int cfg_TopAlphaDefault
    property alias cfg_BottomAlpha: botA.value
    property int cfg_BottomAlphaDefault
    property alias cfg_MonthUpper: upper.checked
    property bool cfg_MonthUpperDefault
    property alias cfg_Scale: scaleSlider.value
    property int cfg_ScaleDefault
    property alias cfg_Use24h: use24.checked
    property bool cfg_Use24hDefault
    property alias cfg_ShowTime: showTime.checked
    property bool cfg_ShowTimeDefault
    property alias cfg_ShowWeekday: showWeekday.checked
    property bool cfg_ShowWeekdayDefault

    Kirigami.FormLayout {
        KQuickControls.ColorButton { Kirigami.FormData.label: i18n("Day number colour:"); color: cfg_Accent; onColorChanged: cfg_Accent = color; dialogTitle: i18n("Day number colour") }
        KQuickControls.ColorButton { Kirigami.FormData.label: i18n("Text colour:"); color: cfg_TextColor; onColorChanged: cfg_TextColor = color; dialogTitle: i18n("Text colour") }
        RowLayout {
            Kirigami.FormData.label: i18n("Number at the top:")
            QQC2.Slider { id: topA; from: 0; to: 100; stepSize: 1; Layout.preferredWidth: Kirigami.Units.gridUnit * 12 }
            QQC2.Label { text: topA.value + "%" }
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Number at the bottom:")
            QQC2.Slider { id: botA; from: 0; to: 100; stepSize: 1; Layout.preferredWidth: Kirigami.Units.gridUnit * 12 }
            QQC2.Label { text: botA.value + "%" }
        }
        QQC2.TextField { id: numeralField; Kirigami.FormData.label: i18n("Day number font:"); placeholderText: "Gobold Bold" }
        QQC2.TextField { id: textField; Kirigami.FormData.label: i18n("Text font:"); placeholderText: "Porter" }
        RowLayout {
            Kirigami.FormData.label: i18n("Size:")
            QQC2.Slider { id: scaleSlider; from: 40; to: 250; stepSize: 5; Layout.preferredWidth: Kirigami.Units.gridUnit * 12 }
            QQC2.Label { text: scaleSlider.value + "%" }
        }
        QQC2.CheckBox { id: upper; Kirigami.FormData.label: i18n("Month:"); text: i18n("UPPERCASE") }
        QQC2.CheckBox { id: showTime; Kirigami.FormData.label: i18n("Show:"); text: i18n("Time") }
        QQC2.CheckBox { id: showWeekday; text: i18n("Weekday") }
        QQC2.CheckBox { id: use24; Kirigami.FormData.label: i18n("Clock:"); text: i18n("24-hour") }
        QQC2.Label { text: i18n("Missing fonts fall back to the system sans."); opacity: 0.7 }
    }
}
