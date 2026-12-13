/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The menu closing, as the island's panel does: its content goes at once (Plasma hides the popup, so
// whatever was launched isn't held up) and the bare outline, with its blur, folds back into the icon.
// Drawn in a window of its own that takes no keyboard or clicks, gone once it has folded. The window
// is put up, empty, while the menu is open: making it only on closing left a blink without the menu.

import QtQuick

Window {
    id: ghost

    property var isla
    property alias grow: shrink
    signal finished()

    transientParent: null
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus

    // Ready under the open menu, drawing nothing.
    function prepare(popup) {
        if (!effects.item)
            return
        effects.item.overlay(ghost, popup, false)
        visible = true
    }
    // In front, over where the popup was, from the size its outline had.
    function start(popup, width, height, originX, originWidth) {
        if (!effects.item)
            return false
        effects.item.overlay(ghost, popup, true)
        shrink.originX = originX
        shrink.originWidth = originWidth
        shrink.close(width, height)
        shape.visible = true
        visible = true
        blur()
        return true
    }
    function blur() {
        if (effects.item && visible && shape.visible)
            effects.item.apply(ghost, isla.blur, Qt.rect(shape.bodyX, 0, shape.bodyWidth, shape.bodyHeight), shape.radius, shape.ears, shape.pill)
    }

    Loader {
        id: effects
        source: "IslaEffectsHost.qml"
    }
    IslaGrow {
        id: shrink
        fullX: ghost.isla.ears
        fullWidth: ghost.width - 2 * ghost.isla.ears
        fullHeight: ghost.height
        onArrived: ghost.finished()
    }
    IslaShape {
        id: shape
        visible: false
        anchors.fill: parent
        bodyX: shrink.bodyX
        bodyWidth: shrink.bodyWidth
        bodyHeight: shrink.bodyHeight
        radius: ghost.isla.radius
        ears: ghost.isla.ears
        pill: ghost.isla.pill
        fill: Qt.alpha(ghost.isla.colors.window, ghost.isla.fillOpacity)
        edge: ghost.isla.lightLook
        onBodyXChanged: Qt.callLater(ghost.blur)
        onBodyWidthChanged: Qt.callLater(ghost.blur)
        onBodyHeightChanged: Qt.callLater(ghost.blur)
    }
}
