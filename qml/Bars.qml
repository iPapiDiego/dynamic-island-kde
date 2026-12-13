import QtQuick
import "logic.js" as L

// The equaliser on the music pill: seven round bars, tallest in the middle. With a sound level (0..1)
// they follow it; without one (-1) they play a loop.
Row {
    id: bars

    property bool running: false
    // The pink-to-cyan fade; off, every bar takes color (the cover's).
    property bool rainbow: true
    property color color: palette.brightText
    // The music's peak level, or -1 when it isn't being measured.
    property real level: -1
    readonly property bool live: running && level >= 0
    property real phase: 0
    // The loudest level heard lately. The bars are measured against it, so they move at any volume.
    property real peak: 0

    spacing: 1.5
    height: 18

    // Keeps the bars from moving in lockstep while following the level. Moved on with each new
    // level rather than by a timer of its own, so the bars redraw only when the sound is measured.
    // The level comes about every 40 ms; 0.23 a step keeps the old sway of 0.35 every 60 ms.
    onLevelChanged: if (live) {
        peak = Math.max(level, peak * 0.99, 0.02)
        phase += 0.23
    }

    Gradient {
        id: fade
        GradientStop { position: 0; color: "#ff2e97" }
        GradientStop { position: 0.5; color: "#8b5cf6" }
        GradientStop { position: 1; color: "#22d3ee" }
    }

    Repeater {
        model: 7
        Rectangle {
            id: bar
            required property int index
            objectName: "bar" + index
            width: 3
            radius: 1.5
            color: bars.color
            gradient: bars.rainbow ? fade : null
            anchors.verticalCenter: parent.verticalCenter
            // Reads running so it settles back to a dot when the loop stops; an assignment would break the binding.
            height: bars.live ? L.waveHeight(bars.level / Math.max(bars.peak, 0.02), bar.index, bars.phase) : (bars.running, 3)

            SequentialAnimation on height {
                running: bars.running && !bars.live && bars.visible
                loops: Animation.Infinite

                NumberAnimation {
                    to: [8, 11, 15, 18, 14, 12, 7][bar.index]
                    duration: [380, 520, 430, 490, 410, 540, 450][bar.index]
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: [3, 5, 6, 7, 5, 4, 3][bar.index]
                    duration: [380, 520, 430, 490, 410, 540, 450][bar.index]
                    easing.type: Easing.InOutSine
                }
            }
        }
    }
}
