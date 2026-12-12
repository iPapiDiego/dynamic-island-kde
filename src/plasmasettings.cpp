#include "plasmasettings.h"

#include <KConfig>
#include <KConfigGroup>
#include <QSettings>
#include <QStandardPaths>

namespace
{
const QString kSilenced = QStringLiteral("plasma/silencedPopups");
}

PlasmaSettings::PlasmaSettings(QObject *parent)
    : PlasmaSettings(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation), parent)
{
}

PlasmaSettings::PlasmaSettings(const QString &configDir, QObject *parent)
    : QObject(parent)
    , m_dir(configDir)
{
}

// Plasma only notices changes announced for a config opened by its plain name.
QString PlasmaSettings::file(const QString &name) const
{
    return m_dir == QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) ? name : m_dir + QLatin1Char('/') + name;
}

void PlasmaSettings::setOsdEnabled(bool on)
{
    KConfig rc(file(QStringLiteral("plasmarc")), KConfig::NoGlobals);
    KConfigGroup group(&rc, QStringLiteral("OSD"));
    if (on)
        group.deleteEntry("Enabled", KConfig::Notify);
    else
        group.writeEntry("Enabled", false, KConfig::Notify);
    rc.sync();
}

bool PlasmaSettings::osdEnabled() const
{
    KConfig rc(file(QStringLiteral("plasmarc")), KConfig::NoGlobals);
    return KConfigGroup(&rc, QStringLiteral("OSD")).readEntry("Enabled", true);
}

QString PlasmaSettings::islandConfig() const
{
    return m_dir + QStringLiteral("/dynamic-island.conf");
}

void PlasmaSettings::setPopupsEnabled(bool on)
{
    QSettings island(islandConfig(), QSettings::IniFormat);
    QStringList silenced = island.value(kSilenced).toStringList();
    // Older versions silenced every app and kept no list. In an island that has run before, those
    // switches are its own.
    const bool adopt = !on && !island.contains(kSilenced) && island.value(QStringLiteral("behaviour/tourSeen")).toBool();

    KConfig rc(file(QStringLiteral("plasmanotifyrc")), KConfig::NoGlobals);
    KConfigGroup apps(&rc, QStringLiteral("Applications"));
    if (on) {
        for (const QString &name : std::as_const(silenced))
            apps.group(name).deleteEntry("ShowPopups", KConfig::Notify);
        silenced.clear();
    } else {
        for (const QString &name : apps.groupList()) {
            KConfigGroup app(&apps, name);
            const bool shown = app.readEntry("ShowPopups", true);
            if (shown)
                app.writeEntry("ShowPopups", false, KConfig::Notify);
            if ((shown || adopt) && !silenced.contains(name))
                silenced << name;
        }
    }
    // The list first: a switch that is off but not listed would never come back.
    island.setValue(kSilenced, silenced);
    island.sync();
    rc.sync();
}

void PlasmaSettings::hidePopupsFor(const QString &desktopEntry)
{
    if (desktopEntry.isEmpty() || !popupsEnabled(desktopEntry))
        return;
    QSettings island(islandConfig(), QSettings::IniFormat);
    QStringList silenced = island.value(kSilenced).toStringList();
    if (!silenced.contains(desktopEntry))
        island.setValue(kSilenced, silenced << desktopEntry);
    island.sync();
    KConfig rc(file(QStringLiteral("plasmanotifyrc")), KConfig::NoGlobals);
    KConfigGroup(&rc, QStringLiteral("Applications")).group(desktopEntry).writeEntry("ShowPopups", false, KConfig::Notify);
    rc.sync();
}

bool PlasmaSettings::popupsEnabled(const QString &desktopEntry) const
{
    KConfig rc(file(QStringLiteral("plasmanotifyrc")), KConfig::NoGlobals);
    return KConfigGroup(&rc, QStringLiteral("Applications")).group(desktopEntry).readEntry("ShowPopups", true);
}
