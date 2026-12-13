import QtQuick
import "logic.js" as L
import org.kde.kirigami as Kirigami

Column {
    id: card

    property var player: null
    // The island's song clock, shared (see MusicPlayer.clock).
    property LivePosition clock: null
    readonly property real position: clock ? clock.value : 0
    property string artUrl: ""
    property color tint: palette.windowText
    property bool coverHidden: false
    // One row (cover, title and the three buttons) with a thin progress line under it, about as tall as
    // the "Nothing playing" card, instead of three rows.
    property bool compact: false
    readonly property bool playing: player !== null && player.playbackStatus === L.Status.Playing
    readonly property bool hasLength: player !== null && player.length > 0

    spacing: compact ? 6 : 10

    Row {
        width: parent.width
        spacing: 12
        CoverArt {
            id: cover
            objectName: "cardCover"
            // Hidden while the pill's cover flies in to take its place.
            opacity: card.coverHidden ? 0 : 1
            width: card.compact && card.player ? 48 : 56
            height: width
            radius: 10
            source: card.player ? card.artUrl : ""
            fallbackIcon: card.player ? card.player.iconName || card.player.desktopEntry || "" : ""
        }
        Column {
            width: card.width - cover.width - 12 - (miniControls.visible ? miniControls.width + 12 : 0)
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                width: parent.width
                text: card.player ? card.player.track : qsTr("Nothing playing")
                color: card.player ? palette.windowText : palette.placeholderText
                font.pixelSize: Math.round(14 * Kirigami.Theme.defaultFont.pointSize / 10)
                font.weight: card.player ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: card.player !== null
                text: card.player ? card.player.artist : ""
                color: palette.placeholderText
                font.pixelSize: Math.round(12 * Kirigami.Theme.defaultFont.pointSize / 10)
                elide: Text.ElideRight
            }
        }
        Row {
            id: miniControls
            objectName: "miniControls"
            visible: card.compact && card.player !== null
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            ControlButton {
                anchors.verticalCenter: parent.verticalCenter
                iconName: "media-skip-backward"
                iconSize: 14
                enabled: card.player !== null && card.player.canGoPrevious
                onClicked: card.player.Previous()
            }
            Rectangle {
                width: 30
                height: 30
                radius: 15
                color: palette.windowText
                ControlButton {
                    anchors.centerIn: parent
                    iconName: card.playing ? "media-playback-pause" : "media-playback-start"
                    iconSize: 15
                    iconColor: palette.window
                    onClicked: card.player.PlayPause()
                }
            }
            ControlButton {
                anchors.verticalCenter: parent.verticalCenter
                iconName: "media-skip-forward"
                iconSize: 14
                enabled: card.player !== null && card.player.canGoNext
                onClicked: card.player.Next()
            }
        }
    }

    Column {
        visible: card.hasLength
        width: parent.width
        spacing: 4
        Rectangle {
            width: parent.width
            height: 3
            radius: 1.5
            color: palette.button
            Rectangle {
                objectName: "cardProgressFill"
                width: card.hasLength ? parent.width * Math.min(1, card.position / card.player.length) : 0
                height: parent.height
                radius: parent.radius
                color: card.tint
            }
        }
        Item {
            visible: !card.compact
            width: parent.width
            height: card.compact ? 0 : elapsed.implicitHeight
            Text {
                id: elapsed
                text: card.hasLength ? L.formatTime(card.position) : ""
                color: palette.placeholderText
                font.pixelSize: Math.round(11 * Kirigami.Theme.defaultFont.pointSize / 10)
                font.features: { "tnum": 1 }
            }
            Text {
                anchors.right: parent.right
                text: card.hasLength ? L.formatTime(card.player.length) : ""
                color: palette.placeholderText
                font.pixelSize: Math.round(11 * Kirigami.Theme.defaultFont.pointSize / 10)
                font.features: { "tnum": 1 }
            }
        }
    }

    Row {
        visible: card.player !== null && !card.compact
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 20
        ControlButton {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "media-skip-backward"
            iconSize: 16
            enabled: card.player !== null && card.player.canGoPrevious
            onClicked: card.player.Previous()
        }
        Rectangle {
            width: 38
            height: 38
            radius: 19
            color: palette.windowText
            ControlButton {
                anchors.centerIn: parent
                iconName: card.playing ? "media-playback-pause" : "media-playback-start"
                iconSize: 18
                iconColor: palette.window
                onClicked: card.player.PlayPause()
            }
        }
        ControlButton {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "media-skip-forward"
            iconSize: 16
            enabled: card.player !== null && card.player.canGoNext
            onClicked: card.player.Next()
        }
    }
}
