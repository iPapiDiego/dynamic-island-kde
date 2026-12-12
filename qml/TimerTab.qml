import QtQuick
import "logic.js" as L
import org.kde.kirigami as Kirigami

Item {
    id: tab

    property bool hour12: false

    property var timer
    property int setMinutes: 25
    readonly property bool active: timer.running || timer.paused
    readonly property real leftMs: timer.paused ? timer.pausedRemainingMs : timer.remainingMs
    readonly property string clock: active ? L.countdownText(leftMs) : setMinutes + ":00"

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 14
        spacing: 0

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property int split: tab.clock.lastIndexOf(":")
            Text {
                text: tab.clock.slice(0, parent.split)
                color: palette.windowText
                font.pixelSize: Math.round(84 * Kirigami.Theme.defaultFont.pointSize / 10)
                font.weight: Font.ExtraLight
                font.letterSpacing: -2
                font.features: { "tnum": 1 }
            }
            Text {
                anchors.baseline: parent.children[0].baseline
                text: tab.clock.slice(parent.split)
                color: palette.placeholderText
                font.pixelSize: Math.round(40 * Kirigami.Theme.defaultFont.pointSize / 10)
                font.weight: Font.Light
                font.features: { "tnum": 1 }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: !tab.active ? qsTr("Drag the tape or scroll to set")
                : tab.timer.paused ? qsTr("Paused")
                : qsTr("Ends at %1").arg(L.clockTime(new Date(tab.timer.endMs), tab.hour12))
            color: palette.placeholderText
            font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
        }

        Item { width: 1; height: 22 }

        Tape {
            objectName: "tape"
            anchors.horizontalCenter: parent.horizontalCenter
            width: 640
            height: 56
            minutes: tab.active ? tab.leftMs / 60000 : tab.setMinutes
            interactive: !tab.active
            onPicked: m => tab.setMinutes = m
        }

        Item { width: 1; height: 18 }

        Row {
            visible: !tab.active
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Repeater {
                model: [1, 3, 5, 10, 15, 25, 45, 60]
                delegate: Pill {
                    required property int modelData
                    required property int index
                    objectName: "preset-" + modelData
                    height: 30
                    text: index === 7 ? qsTr("%1 min").arg(modelData) : String(modelData)
                    selected: tab.setMinutes === modelData
                    onClicked: tab.setMinutes = modelData
                }
            }
            Item { width: 4; height: 1 }
            Pill {
                objectName: "timerStart"
                text: qsTr("Start")
                primary: true
                onClicked: tab.timer.start(tab.setMinutes)
            }
            Pill {
                objectName: "pomodoroStart"
                height: 30
                text: qsTr("Pomodoro")
                toolTip: qsTr("25 minutes of focus, then a 5 minute break; every fourth break is 15 minutes")
                onClicked: tab.timer.startPomodoro()
            }
        }

        Text {
            objectName: "pomodoroPhase"
            visible: tab.active && tab.timer.pomodoro === true
            anchors.horizontalCenter: parent.horizontalCenter
            bottomPadding: 10
            text: !tab.timer.pomodoro ? "" : qsTr("%1 · round %2").arg(tab.timer.phase === "work" ? qsTr("Focus") : tab.timer.phase === "longBreak" ? qsTr("Long break") : qsTr("Break")).arg(tab.timer.round)
            color: tab.timer.phase === "work" ? "#ff6b5a" : "#30d158"
            font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
            font.weight: Font.DemiBold
        }

        Row {
            visible: tab.active
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            Pill {
                objectName: "timerReset"
                iconName: "edit-undo"
                toolTip: qsTr("Reset")
                onClicked: tab.timer.reset()
            }
            Pill {
                objectName: "timerToggle"
                primary: true
                iconName: tab.timer.running ? "media-playback-pause" : "media-playback-start"
                text: tab.timer.running ? qsTr("Pause") : qsTr("Resume")
                onClicked: tab.timer.running ? tab.timer.pause() : tab.timer.resume()
            }
            Pill {
                objectName: "timerAdd1"
                text: qsTr("+1 min")
                onClicked: tab.timer.addMinutes(1)
            }
            Pill {
                objectName: "timerAdd5"
                text: qsTr("+5 min")
                onClicked: tab.timer.addMinutes(5)
            }
            Pill {
                objectName: "pomodoroSkip"
                visible: tab.timer.pomodoro === true
                text: qsTr("Skip")
                toolTip: qsTr("End this phase and start the next")
                onClicked: tab.timer.skipPhase()
            }
        }
    }
}
