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
    property int savedOpacity: -1
    property bool translucent: false
    property string look: "notch"
    property int savedEars: 8
    property int barHeight: 32

    // The island's rules (qml/Island.qml and Main.qml), for its open panel.
    readonly property real fillOpacity: L.islandOpacity(savedOpacity, translucent) / 100
    readonly property bool glass: fillOpacity < 0.999
    // Whether KWin blurs what shows through.
    readonly property bool blur: translucent && glass
    readonly property bool pill: look === "pill"
    readonly property int ears: pill ? 0 : Math.max(0, savedEars)
    readonly property int radius: pill ? Math.max(L.panelRadius, barHeight / 2) : L.panelRadius
    readonly property int gap: pill ? L.pillGap : 0
    // A faint edge, on light looks only.
    readonly property bool lightLook: custom !== "" ? colors.light === true : light

    readonly property bool light: theme === "light" || (theme === "system" && Kirigami.Theme.backgroundColor.hslLightness > 0.5)
    readonly property var colors: L.themeColors(light, custom, glass)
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
        Settings {}
    }

    // A new reader each time: it sees what the island's settings window has saved since.
    function reload() {
        const saved = reader.createObject(style, { location: style.file, category: "style" })
        theme = saved.value("theme", "dark") || "dark"
        custom = saved.value("color", "")
        accent = saved.value("accent", "") || "#0a84ff"
        savedOpacity = number(saved.value("opacity"), -1)
        translucent = String(saved.value("translucent", "false")) === "true"
        look = saved.value("look", "notch") || "notch"
        saved.destroy()
        const shape = reader.createObject(style, { location: style.file, category: "shape" })
        savedEars = number(shape.value("ears"), 8)
        barHeight = number(shape.value("height"), 32)
        shape.destroy()
    }

    function number(value, fallback) {
        const n = parseInt(value, 10)
        return isNaN(n) ? fallback : n
    }

    Component.onCompleted: reload()
}
