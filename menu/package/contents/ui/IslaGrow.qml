/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The outline's size while the menu opens: it grows out of the menu's icon with the island's springs
// (Spring.qml, copied in by CMake), the width leading and the height a touch softer. At rest it is the
// whole body and nothing ticks.

import QtQuick

Item {
    id: grow

    // The body once open, and the icon it comes out of (its centre and width), in the popup's coordinates.
    property real fullX: 0
    property real fullWidth: 0
    property real fullHeight: 0
    property real originX: 0
    property real originWidth: 0

    property bool opening: false
    readonly property bool running: widthSpring.running || heightSpring.running
    onRunningChanged: if (!running) opening = false

    readonly property real bodyWidth: opening ? widthSpring.value : fullWidth
    readonly property real bodyHeight: opening ? heightSpring.value : fullHeight
    // The centre travels from the icon's to the body's as the width gets there.
    readonly property real travelled: fullWidth > originWidth ? (bodyWidth - originWidth) / (fullWidth - originWidth) : 1
    readonly property real bodyX: opening ? originX + (fullX + fullWidth / 2 - originX) * travelled - bodyWidth / 2 : fullX

    function open() {
        restart(widthSpring, originWidth)
        restart(heightSpring, 0)
        opening = true
    }
    function restart(spring, from) {
        spring.stop()
        spring.velocity = 0
        spring.value = from
        spring.start()
    }

    visible: false

    // The island's own springs for opening (qml/Island.qml). A spring starts by itself when its target
    // changes; outside an opening (the popup being resized) there's nothing to animate.
    Spring {
        id: widthSpring
        target: grow.fullWidth
        response: 0.36; dampingRatio: 0.78; minimum: 0
        onTargetChanged: if (!grow.opening) stop()
    }
    Spring {
        id: heightSpring
        target: grow.fullHeight
        response: 0.4; dampingRatio: 0.8; minimum: 0
        onTargetChanged: if (!grow.opening) stop()
    }
}
