/*
    SPDX-FileCopyrightText: 2013 Marco Martin <mart@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/
// Menú Isla: copy of Kickoff (plasma-desktop v6.8.4). Changed on 2026-12-13 to read Kickoff's translations.

import QtQuick

import org.kde.plasma.configuration as PlasmaConfig

PlasmaConfig.ConfigModel {
    PlasmaConfig.ConfigCategory {
        name: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@title:group for configuration dialog page", "General")
        icon: "preferences-desktop-plasma"
        source: "ConfigGeneral.qml"
    }
}
