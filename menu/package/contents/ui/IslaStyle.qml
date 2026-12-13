/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The island's look, read from its own config file (never written here) and turned into colours with
// the island's formulas: code/logic.js is the island's qml/logic.js, copied in by CMake. Without the
// island installed the file is missing and the menu is dark.

import QtQuick
import QtCore
import org.kde.kirigami as Kirigami
import "../code/logic.js" as L

Item {
    id: style

    property url file: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/dynamic-island.conf"
    property string theme: "dark"
    property string custom: ""
    property color accent: "#0a84ff"

    readonly property bool light: theme === "light" || (theme === "system" && Kirigami.Theme.backgroundColor.hslLightness > 0.5)
    readonly property var colors: L.themeColors(light, custom, false)
    // Light washes over the background, for anything raised above it.
    readonly property var washes: L.themeColors(light, custom, true)
    // White, unless the accent is too pale for it.
    readonly property color accentText: L.contrastRatio(accent, "#ffffff") >= 3 ? "#ffffff" : "#000000"

    // The system's own colour scheme, for the "system" theme.
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window

    // No declared properties: Qt's Settings writes the default of every declared one that the file
    // lacks. Reading with value() writes nothing.
    Component {
        id: reader
        Settings { category: "style" }
    }

    // A new reader each time: it sees what the island's settings window has saved since.
    function reload() {
        const saved = reader.createObject(style, { location: style.file })
        theme = saved.value("theme", "dark") || "dark"
        custom = saved.value("color", "")
        accent = saved.value("accent", "") || "#0a84ff"
        saved.destroy()
    }

    Component.onCompleted: reload()
}
