import QtQuick
import org.kde.kirigami as Kirigami
import "weather.js" as W

// The time and weather in the middle of the music pill, as the idle pill shows them.
Row {
    id: clock

    property string time: ""
    property bool showTime: true
    property bool showWeather: false
    property var weather: null

    spacing: 7

    Text {
        objectName: "pillClockTime"
        visible: clock.showTime
        anchors.verticalCenter: parent.verticalCenter
        text: clock.time
        color: palette.windowText
        font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }
    Rectangle {
        visible: clock.showTime && clock.showWeather
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: 12
        color: palette.dark
    }
    Kirigami.Icon {
        visible: clock.showWeather
        anchors.verticalCenter: parent.verticalCenter
        width: 14
        height: 14
        source: W.describe(clock.weather ? clock.weather.code : -1).icon
        color: palette.windowText
        isMask: true
    }
    Text {
        objectName: "pillClockWeather"
        visible: clock.showWeather
        anchors.verticalCenter: parent.verticalCenter
        text: clock.weather ? clock.weather.temperature + "°" : ""
        color: palette.windowText
        font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }
}
