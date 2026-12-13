/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// A button's background, like the island's: a rounded wash that lightens under the pointer and while
// it is the chosen one, with a ring when reached with the keys.

import QtQuick

Rectangle {
    required property Item button
    // Whether it shows without the pointer on it.
    property bool filled: true

    radius: height / 2
    color: button.down ? kickoff.isla.washes.dark
         : button.hovered || button.checked ? kickoff.isla.washes.button
         : filled ? kickoff.isla.washes.base
         : "transparent"
    border.width: button.visualFocus ? 2 : 0
    border.color: kickoff.isla.accent
}
