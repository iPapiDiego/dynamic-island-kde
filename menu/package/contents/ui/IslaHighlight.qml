/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What marks the item under the pointer or chosen with the keys: a rounded wash, or the accent for
// the category whose apps are showing. Takes the place of the theme's highlight.

import QtQuick

Rectangle {
    property bool hovered: false
    property bool pressed: false
    property bool selected: false
    // Moved with the keys: ringed, so it can't be taken for the pointer's.
    property bool keyboard: false

    radius: 12
    color: selected ? kickoff.isla.accent
         : pressed ? kickoff.isla.washes.dark
         : hovered ? kickoff.isla.washes.alternateBase
         : "transparent"
    border.width: keyboard ? 2 : 0
    border.color: selected ? kickoff.isla.accentText : kickoff.isla.accent
}
