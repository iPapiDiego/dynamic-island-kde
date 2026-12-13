/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The outline's size while the menu opens or closes: it grows out of the menu's icon, or goes back into
// it, with the island's springs (Spring.qml, copied in by CMake), the width leading and the height a
// touch softer. At rest it is the whole body and nothing ticks.

import QtQuick

Item {
    id: grow

    // The body once open, and the icon it comes out of (its centre and width), in the window's coordinates.
    property real fullX: 0
    property real fullWidth: 0
    property real fullHeight: 0
    property real originX: 0
    property real originWidth: 0

    property bool opening: false
    property bool closing: false
    // The closing shape has folded away; said once.
    signal arrived()
    property bool done: true

    readonly property bool running: widthSpring.running || heightSpring.running
    onRunningChanged: {
        if (!running) {
            opening = false
            arrive()
        }
    }

    readonly property bool moving: opening || closing
    readonly property real bodyWidth: moving ? widthSpring.value : fullWidth
    readonly property real bodyHeight: moving ? heightSpring.value : fullHeight
    // The centre travels from the icon's to the body's as the width gets there.
    readonly property real travelled: fullWidth > originWidth ? (bodyWidth - originWidth) / (fullWidth - originWidth) : 1
    readonly property real bodyX: moving ? originX + (fullX + fullWidth / 2 - originX) * travelled - bodyWidth / 2 : fullX
    // Folded is enough: waiting for the spring to settle would only show it bounce at the icon.
    onBodyHeightChanged: if (bodyHeight <= 0.5) arrive()

    // From the icon, or from the size a closing shape had got down to.
    function open(width, height) {
        done = true
        closing = false
        restart(widthSpring, width ?? originWidth)
        restart(heightSpring, height ?? 0)
        opening = true
    }
    // From the size it has now, back to the icon.
    function close(width, height) {
        done = true
        opening = false
        closing = true
        restart(widthSpring, width)
        restart(heightSpring, height)
        done = false
    }
    function arrive() {
        if (!closing || done)
            return
        done = true
        widthSpring.stop()
        heightSpring.stop()
        arrived()
    }
    function restart(spring, from) {
        spring.stop()
        spring.velocity = 0
        spring.value = from
        spring.start()
    }

    visible: false

    // The island's own springs for its panel (qml/Island.qml). A spring starts by itself when its target
    // changes; outside an opening or closing (the popup being resized) there's nothing to animate.
    Spring {
        id: widthSpring
        target: grow.closing ? grow.originWidth : grow.fullWidth
        response: 0.36; dampingRatio: 0.78; minimum: 0
        onTargetChanged: if (!grow.moving) stop()
    }
    Spring {
        id: heightSpring
        target: grow.closing ? 0 : grow.fullHeight
        response: 0.4; dampingRatio: 0.8; minimum: 0
        onTargetChanged: if (!grow.moving) stop()
    }
}
