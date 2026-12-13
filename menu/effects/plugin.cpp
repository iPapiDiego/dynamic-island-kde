/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "islaeffects.h"

#include <QQmlExtensionPlugin>
#include <qqml.h>

// Loaded by the menu's `import "effects"`.
class IslaEffectsPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)

public:
    void registerTypes(const char *uri) override { qmlRegisterType<IslaEffects>(uri, 1, 0, "IslaEffects"); }
};

#include "plugin.moc"
