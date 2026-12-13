/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The island's outline (qml/Island.qml) for the open menu: a notch whose ears curve into the panel
// above or, in the pill look, a floating rounded box. The body starts at bodyX and the ears reach out
// from it on both sides.

import QtQuick
import QtQuick.Shapes

Shape {
    id: shape

    property real bodyX: 0
    property real bodyWidth: width
    property real bodyHeight: height
    property real radius: 30
    property real ears: 0
    property bool pill: false
    property color fill
    // A faint edge, for light looks.
    property bool edge: false

    readonly property real r: Math.max(0, Math.min(radius, bodyHeight / 2, bodyWidth / 2))
    readonly property real ear: pill ? 0 : Math.max(0, Math.min(ears, bodyHeight - r))
    // The pill's top corners; only one of this and the ears is ever non-zero, so one arc serves both.
    readonly property real topR: pill ? r : 0
    readonly property real corner: ear + topR
    readonly property int turn: topR > 0 ? PathArc.Clockwise : PathArc.Counterclockwise

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: shape.fill
        strokeWidth: shape.edge ? 1 : -1
        strokeColor: Qt.rgba(0, 0, 0, 0.14)
        startX: shape.bodyX + shape.topR - shape.ear; startY: 0
        PathLine { x: shape.bodyX + shape.bodyWidth + shape.ear - shape.topR; y: 0 }
        PathArc { x: shape.bodyX + shape.bodyWidth; y: shape.corner; radiusX: shape.corner; radiusY: shape.corner; direction: shape.turn }
        PathLine { x: shape.bodyX + shape.bodyWidth; y: shape.bodyHeight - shape.r }
        PathArc { x: shape.bodyX + shape.bodyWidth - shape.r; y: shape.bodyHeight; radiusX: shape.r; radiusY: shape.r }
        PathLine { x: shape.bodyX + shape.r; y: shape.bodyHeight }
        PathArc { x: shape.bodyX; y: shape.bodyHeight - shape.r; radiusX: shape.r; radiusY: shape.r }
        PathLine { x: shape.bodyX; y: shape.corner }
        PathArc { x: shape.bodyX + shape.topR - shape.ear; y: 0; radiusX: shape.corner; radiusY: shape.corner; direction: shape.turn }
    }
}
