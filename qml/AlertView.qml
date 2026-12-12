import QtQuick
import org.kde.kirigami as Kirigami

// What the closed pill shows for a moment: a volume or brightness level, a notification, a device, the charger, a picked colour, or a finished job.
Item {
    id: view

    property var alert: null
    property bool shown: false
    // Keeps the last alert on screen while the pill fades back.
    property var a: ({ kind: "" })
    onAlertChanged: if (alert) a = alert
    // A notification's action button, by its key.
    signal buttonClicked(string key)
    readonly property bool hasButtons: a.kind === "notification" && !!a.buttons && a.buttons.length > 0

    anchors.fill: parent
    opacity: shown ? 1 : 0
    visible: opacity > 0
    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation { duration: view.shown ? 90 : 0 }
            NumberAnimation { duration: view.shown ? 180 : 90 }
        }
    }

    Row {
        visible: view.a.kind === "volume" || view.a.kind === "brightness"
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 10
        Kirigami.Icon {
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            source: view.a.kind === "brightness" ? "brightness-high-symbolic"
                  : view.a.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
            color: palette.windowText
            isMask: true
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 16 - levelText.width - 2 * parent.spacing
            height: 6
            radius: 3
            color: palette.button
            Rectangle {
                width: parent.width * Math.min(1, Math.max(0, (view.a.value || 0) / 100))
                height: parent.height
                radius: 3
                color: view.a.muted ? palette.mid : palette.windowText
                Behavior on width { NumberAnimation { duration: 120 } }
            }
        }
        Text {
            id: levelText
            objectName: "alertLevelText"
            width: 28
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: Math.round(view.a.value || 0)
            color: palette.windowText
            font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }

    // Only the alert showing is built.
    function part(kind) {
        switch (kind) {
        case "job":
            return jobPart
        case "notification":
            return notificationPart
        case "color":
            return colorPart
        case "power":
            return powerPart
        case "event":
            return eventPart
        case "vpn":
            return vpnPart
        case "memory":
        case "heat":
            return memoryPart
        case "internet":
            return internetPart
        case "disk":
            return diskPart
        case "numlock":
            return numlockPart
        case "capslock":
            return capslockPart
        case "privacy":
            return privacyPart
        case "device":
            return devicePart
        }
        return null
    }
    Loader {
        anchors.fill: parent
        sourceComponent: view.part(view.a.kind)
    }

    Component {
        id: jobPart
        Item {
            Item {
                objectName: "jobAlert"
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                Kirigami.Icon {
                    id: jobIcon
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: view.a.ok ? "emblem-success" : "emblem-error"
                    color: view.a.ok ? "#30d158" : "#ff6b6b"
                    isMask: true
                }
                Column {
                    anchors.left: jobIcon.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Text {
                        objectName: "jobAlertTitle"
                        width: parent.width
                        text: view.a.title || ""
                        color: view.a.ok ? palette.windowText : "#ff8a8a"
                        font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        objectName: "jobAlertBody"
                        width: parent.width
                        text: view.a.body || ""
                        color: palette.placeholderText
                        font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    Component {
        id: notificationPart
        Item {
            Item {
                anchors.fill: parent
                anchors.margins: 14
                anchors.topMargin: 12
                // The buttons take the bottom row.
                anchors.bottomMargin: view.hasButtons ? 48 : 14
                Kirigami.Icon {
                    id: appIcon
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    source: view.a.icon || "preferences-desktop-notification-symbolic"
                    fallback: "preferences-desktop-notification-symbolic"
                }
                Column {
                    anchors.left: appIcon.right
                    anchors.leftMargin: 12
                    anchors.right: nowText.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        objectName: "alertTitle"
                        width: parent.width
                        text: view.a.title || ""
                        color: palette.windowText
                        font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: text !== ""
                        width: parent.width
                        text: view.a.body || ""
                        color: palette.placeholderText
                        font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                        elide: Text.ElideRight
                    }
                }
                Text {
                    id: nowText
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 2
                    text: qsTr("now")
                    color: palette.placeholderText
                    font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                }
            }

            Row {
                objectName: "notificationButtons"
                visible: view.hasButtons
                anchors.left: parent.left
                anchors.leftMargin: 58
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                spacing: 6
                Repeater {
                    model: view.hasButtons ? view.a.buttons : []
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        objectName: "notificationButton" + index
                        width: Math.min(150, label.implicitWidth + 24)
                        height: 26
                        radius: 13
                        color: buttonArea.containsMouse ? Qt.rgba(palette.windowText.r, palette.windowText.g, palette.windowText.b, 0.22) : Qt.rgba(palette.windowText.r, palette.windowText.g, palette.windowText.b, 0.12)
                        Text {
                            id: label
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, 126)
                            text: modelData.label
                            color: palette.windowText
                            font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            id: buttonArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: view.buttonClicked(modelData.key)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: colorPart
        Item {
            Row {
                objectName: "colorAlert"
                anchors.centerIn: parent
                spacing: 9
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    radius: 8
                    color: view.a.kind === "color" ? view.a.value : "transparent"
                    border.color: Qt.rgba(palette.windowText.r, palette.windowText.g, palette.windowText.b, 0.25)
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: view.a.kind === "color" ? String(view.a.value).toUpperCase() : ""
                    color: palette.windowText
                    font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Copied")
                    color: palette.placeholderText
                    font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                }
            }
        }
    }

    Component {
        id: powerPart
        Item {
            Row {
                objectName: "powerAlert"
                anchors.centerIn: parent
                spacing: 8
                readonly property string level: String(Math.round((view.a.value || 0) / 20) * 20).padStart(3, "0")
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: "battery-" + parent.level + (view.a.plugged ? "-charging" : "")
                    color: view.a.plugged ? "#4ade80" : palette.windowText
                    isMask: true
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(view.a.value || 0) + "%"
                    color: palette.windowText
                    font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: !view.a.plugged ? qsTr("On battery") : view.a.value >= 100 ? qsTr("Plugged in, full") : qsTr("Charging")
                    color: palette.placeholderText
                    font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                }
            }
        }
    }

    Component {
        id: eventPart
        Item {
            Row {
                objectName: "eventAlert"
                anchors.centerIn: parent
                spacing: 8
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: "view-calendar-symbolic"
                    color: "#5aa9ff"
                    isMask: true
                }
                Text {
                    objectName: "eventAlertTitle"
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, view.a.link ? 140 : 190)
                    text: view.a.title || ""
                    color: palette.windowText
                    font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: view.a.time || ""
                    color: palette.placeholderText
                    font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                }
                Rectangle {
                    visible: !!view.a.link
                    anchors.verticalCenter: parent.verticalCenter
                    width: joinText.implicitWidth + 16
                    height: 20
                    radius: 10
                    color: "#30d158"
                    Text {
                        id: joinText
                        anchors.centerIn: parent
                        text: qsTr("Join")
                        color: "black"
                        font.pixelSize: Math.round(11 * Kirigami.Theme.defaultFont.pointSize / 10)
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }

    Component {
        id: vpnPart
        Item {
            Row {
                objectName: "vpnAlert"
                anchors.centerIn: parent
                spacing: 8
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: "network-vpn-symbolic"
                    color: view.a.on ? "#4ade80" : "#ff9f0a"
                    isMask: true
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 140)
                    text: view.a.name || "VPN"
                    color: palette.windowText
                    font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: view.a.on ? qsTr("connected") : qsTr("disconnected")
                    color: palette.placeholderText
                    font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                }
            }
        }
    }

    Component {
        id: memoryPart
        Item {
            Row {
                objectName: "memoryAlert"
                anchors.centerIn: parent
                spacing: 8
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: view.a.kind === "heat" ? "temperature-warm-symbolic" : "dialog-memory-symbolic"
                    fallback: "dialog-warning"
                    color: "#ff9f0a"
                    isMask: true
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: view.a.kind === "heat" ? qsTr("Processor %1°C").arg(Math.round(view.a.value || 0)) : qsTr("Memory %1% full").arg(Math.round(view.a.value || 0))
                    color: palette.windowText
                    font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: view.a.kind === "heat" ? qsTr("running hot") : qsTr("close some apps")
                    color: palette.placeholderText
                    font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                }
            }
        }
    }

    Component {
        id: internetPart
        Item {
            Row {
                objectName: "internetAlert"
                anchors.centerIn: parent
                spacing: 8
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: view.a.online ? "network-connect-symbolic" : "network-offline-symbolic"
                    color: view.a.online ? "#4ade80" : "#ff9f0a"
                    isMask: true
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: view.a.online ? qsTr("Back online") : qsTr("No internet")
                    color: palette.windowText
                    font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    Component {
        id: diskPart
        Item {
            Row {
                objectName: "diskAlert"
                anchors.centerIn: parent
                spacing: 8
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: "drive-harddisk-symbolic"
                    color: "#ff9f0a"
                    isMask: true
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Drive %1% full").arg(Math.round(view.a.value || 0))
                    color: palette.windowText
                    font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Click to see why")
                    color: palette.placeholderText
                    font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                }
            }
        }
    }

    Component {
        id: numlockPart
        Item {
            Row {
                objectName: "numLockAlert"
                anchors.centerIn: parent
                spacing: 8
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: "input-num-on"
                    fallback: "input-keyboard-symbolic"
                    color: view.a.on ? "#30d158" : palette.windowText
                    isMask: true
                }
                Text {
                    objectName: "numLockAlertText"
                    anchors.verticalCenter: parent.verticalCenter
                    text: view.a.on ? qsTr("Num Lock on") : qsTr("Num Lock off")
                    color: palette.windowText
                    font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    Component {
        id: capslockPart
        Item {
            Row {
                objectName: "capsLockAlert"
                anchors.centerIn: parent
                spacing: 8
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: view.a.on ? "caps-on" : "caps-off"
                    fallback: "input-keyboard-symbolic"
                    color: view.a.on ? "#ff9f0a" : palette.windowText
                    isMask: true
                }
                Text {
                    objectName: "capsLockAlertText"
                    anchors.verticalCenter: parent.verticalCenter
                    text: view.a.on ? qsTr("Caps Lock on") : qsTr("Caps Lock off")
                    color: palette.windowText
                    font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    Component {
        id: privacyPart
        Item {
            Row {
                objectName: "privacyAlert"
                anchors.centerIn: parent
                spacing: 8
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: view.a.device === "camera" ? "camera-web-symbolic" : "audio-input-microphone-symbolic"
                    color: "#ff9f0a"
                    isMask: true
                }
                Text {
                    objectName: "privacyAlertApp"
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 140)
                    text: view.a.app || ""
                    color: palette.windowText
                    font.pixelSize: Math.round(13 * Kirigami.Theme.defaultFont.pointSize / 10)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    objectName: "privacyAlertText"
                    anchors.verticalCenter: parent.verticalCenter
                    text: view.a.device === "camera" ? qsTr("is using the camera") : qsTr("is using the microphone")
                    color: palette.placeholderText
                    font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                }
            }
        }
    }

    Component {
        id: devicePart
        Item {
            Item {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 6
                readonly property bool on: !!view.a.connected

                Rectangle {
                    id: deviceCircle
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 44
                    radius: 22
                    color: parent.on ? "#0b2a52" : palette.base
                    border.color: parent.on ? "#2a5c99" : palette.button
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        source: (view.a.icon || "preferences-system-bluetooth") + "-symbolic"
                        fallback: "preferences-system-bluetooth"
                        color: deviceCircle.parent.on ? "#5aa9ff" : palette.mid
                        isMask: true
                    }
                }
                Column {
                    anchors.left: deviceCircle.right
                    anchors.leftMargin: 12
                    anchors.right: badge.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Text {
                        objectName: "deviceName"
                        width: parent.width
                        text: view.a.name || ""
                        color: deviceCircle.parent.on ? palette.windowText : palette.placeholderText
                        font.pixelSize: Math.round(14 * Kirigami.Theme.defaultFont.pointSize / 10)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        readonly property bool low: view.a.battery >= 0 && view.a.battery <= 15
                        visible: view.a.battery >= 0
                        width: chipRow.implicitWidth + 16
                        height: 22
                        radius: 11
                        color: palette.base
                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 8
                                radius: 2
                                color: "transparent"
                                border.color: chipRow.parent.low ? "#ff6b6b" : palette.mid
                                Rectangle {
                                    x: 1.5
                                    y: 1.5
                                    width: Math.max(1, (parent.width - 3) * Math.max(0, view.a.battery) / 100)
                                    height: parent.height - 3
                                    radius: 1
                                    color: chipRow.parent.low ? "#ff6b6b" : palette.windowText
                                }
                            }
                            Text {
                                objectName: "deviceBattery"
                                anchors.verticalCenter: parent.verticalCenter
                                text: view.a.battery + "%"
                                color: chipRow.parent.low ? "#ff8a8a" : palette.windowText
                                font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                                font.features: { "tnum": 1 }
                            }
                        }
                    }
                }
                Rectangle {
                    id: badge
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    radius: 11
                    color: parent.on ? "#30d158" : palette.button
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 12
                        height: 12
                        source: badge.parent.on ? "checkmark-symbolic" : "window-close-symbolic"
                        color: badge.parent.on ? "#000000" : palette.placeholderText
                        isMask: true
                    }
                }
            }
        }
    }
}
