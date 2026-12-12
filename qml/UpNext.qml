import QtQuick
import "logic.js" as L
import org.kde.kirigami as Kirigami

Column {
    id: up

    property bool hour12: false

    property var calendar: null
    // The holiday calendar (CalendarSource), and whether observances show too.
    property var holidays: null
    property bool observances: true
    property var events: []
    property bool showJoin: true
    // A day picked on the month calendar: its events instead of what's next. null for up next.
    property var day: null
    property var now: () => new Date()
    // A picked day shows this many events, then "+N more".
    property int dayLimit: 4
    signal linkRequested(string url)
    signal dayCleared()

    function load() {
        const mine = !calendar ? [] : day ? calendar.occurrences(day, day) : calendar.upNext(2)
        // Holidays: the picked day's, or today's and tomorrow's ahead of what's next.
        const hol = !holidays ? [] : L.holidayEvents(day ? holidays.occurrences(day, day) : holidays.upNext(3), observances)
        events = L.mergeEvents(day ? hol : hol.slice(0, 2), mine)
    }
    onHolidaysChanged: load()
    onObservancesChanged: load()
    Connections {
        target: up.holidays
        function onChanged() { up.load() }
    }
    readonly property var shown: day ? events.slice(0, dayLimit) : events

    onCalendarChanged: load()
    onDayChanged: load()
    Connections {
        target: up.calendar
        function onChanged() { up.load() }
    }
    // Drop events as they end while the panel stays open.
    Timer { interval: 60000; repeat: true; running: up.visible; onTriggered: up.load() }

    spacing: 10

    Item {
        width: parent.width
        height: heading.implicitHeight
        Text {
            id: heading
            objectName: "upNextHeading"
            text: up.day ? L.dayName(up.day, up.now()).toUpperCase() : qsTr("UP NEXT")
            color: palette.placeholderText
            font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
            font.weight: Font.DemiBold
            font.letterSpacing: 0.6
        }
        Text {
            objectName: "upNextBack"
            visible: up.day !== null
            anchors.right: parent.right
            text: qsTr("Upcoming")
            color: backArea.containsMouse ? palette.windowText : palette.accent
            font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
            MouseArea {
                id: backArea
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: up.dayCleared()
            }
        }
    }

    Repeater {
        model: up.shown
        delegate: Row {
            required property var modelData
            width: up.width
            spacing: 10
            Text {
                width: up.hour12 ? 58 : 48
                text: modelData.holiday ? (modelData.publicHoliday ? qsTr("Holiday") : qsTr("Festival")) : L.eventWhen(modelData, up.hour12)
                color: modelData.holiday ? "#ff9f0a" : palette.placeholderText
                font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                font.features: { "tnum": 1 }
                topPadding: 1
            }
            Column {
                width: parent.width - (up.hour12 ? 68 : 58) - (join.visible ? join.width + 10 : 0)
                spacing: 2
                Text {
                    width: parent.width
                    text: modelData.title
                    color: palette.windowText
                    font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    text: L.eventDetail(modelData, new Date(), up.day !== null)
                    color: palette.placeholderText
                    font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                }
            }
            Pill {
                id: join
                visible: up.showJoin && !!modelData.link
                height: 26
                primary: true
                text: qsTr("Join")
                onClicked: up.linkRequested(modelData.link)
            }
        }
    }

    Text {
        objectName: "upNextMore"
        visible: up.day !== null && up.events.length > up.dayLimit
        text: qsTr("+%1 more").arg(up.events.length - up.dayLimit)
        color: palette.placeholderText
        font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
    }

    Text {
        objectName: "upNextEmpty"
        width: parent.width
        visible: up.events.length === 0
        wrapMode: Text.WordWrap
        color: palette.placeholderText
        font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
        text: !up.calendar || !up.calendar.configured ? qsTr("Add your Google Calendar link to see events here")
            : !up.calendar.loaded ? qsTr("Loading events…")
            : !up.calendar.ok && up.calendar.lastSuccess.getTime() > 0
              ? qsTr("Couldn't reach Google Calendar · last updated %1").arg(L.clockTime(up.calendar.lastSuccess, up.hour12))
            : !up.calendar.ok ? qsTr("Couldn't reach Google Calendar")
            : up.day ? qsTr("Nothing on this day")
            : qsTr("Nothing else today or tomorrow")
    }
}
