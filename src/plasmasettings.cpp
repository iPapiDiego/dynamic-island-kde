#include "plasmasettings.h"

#include <KConfig>
#include <KConfigGroup>
#include <QDirIterator>
#include <QSettings>
#include <QStandardPaths>

namespace
{
const QString kSilenced = QStringLiteral("plasma/silencedPopups");
const QString kSilencedServices = QStringLiteral("plasma/silencedServices");
const QString kDndSwitches = QStringLiteral("plasma/dndSwitches");
// In do-not-disturb, which Plasma also turns on over full-screen apps, it ignores the per-app switches
// for what arrives (and its critical popups then get stuck on screen), so these go off as well.
const char *const kDndKeys[] = {"CriticalInDndMode", "LowPriorityPopups"};

// The names, without suffix, of the files of one kind under some directories.
QStringList namesIn(const QStringList &dirs, const QString &suffix)
{
    QStringList names;
    for (const QString &dir : dirs) {
        QDirIterator it(dir, {QLatin1Char('*') + suffix}, QDir::Files, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            it.next();
            names << it.fileInfo().completeBaseName();
        }
    }
    return names;
}

// Announces only the last write: plasmashell rereads the whole file then, and does its work once
// instead of once per app.
void writePopupSwitches(QList<KConfigGroup> groups, bool on)
{
    for (qsizetype i = 0; i < groups.size(); ++i) {
        const KConfig::WriteConfigFlags flags = i == groups.size() - 1 ? KConfig::Notify : KConfig::Normal;
        if (on)
            groups[i].deleteEntry("ShowPopups", flags);
        else
            groups[i].writeEntry("ShowPopups", false, flags);
    }
}

void silence(KConfigGroup parent, QStringList names, QStringList &silenced, bool adopt)
{
    names << parent.groupList();
    names.removeDuplicates();
    QList<KConfigGroup> off;
    for (const QString &name : std::as_const(names)) {
        KConfigGroup group = parent.group(name);
        const bool shown = group.readEntry("ShowPopups", true);
        if (shown)
            off << group;
        if ((shown || adopt) && !silenced.contains(name))
            silenced << name;
    }
    writePopupSwitches(off, false);
}

void restore(KConfigGroup parent, QStringList &silenced)
{
    QList<KConfigGroup> on;
    for (const QString &name : std::as_const(silenced))
        on << parent.group(name);
    writePopupSwitches(on, true);
    silenced.clear();
}
}

PlasmaSettings::PlasmaSettings(QObject *parent)
    : PlasmaSettings(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation),
                     QStandardPaths::standardLocations(QStandardPaths::ApplicationsLocation),
                     QStandardPaths::locateAll(QStandardPaths::GenericDataLocation, QStringLiteral("knotifications6"), QStandardPaths::LocateDirectory),
                     parent)
{
}

PlasmaSettings::PlasmaSettings(const QString &configDir, const QStringList &appDirs, const QStringList &serviceDirs, QObject *parent)
    : QObject(parent)
    , m_dir(configDir)
    , m_appDirs(appDirs)
    , m_serviceDirs(serviceDirs)
{
    // An install touches its folder several times.
    m_rescan.setSingleShot(true);
    m_rescan.setInterval(1000);
    connect(&m_installs, &QFileSystemWatcher::directoryChanged, &m_rescan, qOverload<>(&QTimer::start));
    connect(&m_rescan, &QTimer::timeout, this, [this] { setPopupsEnabled(false); });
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

    QStringList services = island.value(kSilencedServices).toStringList();
    QStringList dnd = island.value(kDndSwitches).toStringList();

    KConfig rc(file(QStringLiteral("plasmanotifyrc")), KConfig::NoGlobals);
    const KConfigGroup apps(&rc, QStringLiteral("Applications"));
    const KConfigGroup notifyServices(&rc, QStringLiteral("Services"));
    KConfigGroup notifications(&rc, QStringLiteral("Notifications"));
    if (on) {
        m_rescan.stop();
        if (!m_installs.directories().isEmpty())
            m_installs.removePaths(m_installs.directories());
        restore(apps, silenced);
        restore(notifyServices, services);
        for (const QString &key : std::as_const(dnd))
            notifications.deleteEntry(key.toLatin1().constData(), KConfig::Notify);
        dnd.clear();
    } else {
        for (const QString &dir : std::as_const(m_appDirs))
            if (QDir(dir).exists() && !m_installs.directories().contains(dir))
                m_installs.addPath(dir);
        // What Plasma can't match to an installed app it files under "@other".
        silence(apps, namesIn(m_appDirs, QStringLiteral(".desktop")) << QStringLiteral("@other"), silenced, adopt);
        silence(notifyServices, namesIn(m_serviceDirs, QStringLiteral(".notifyrc")), services, false);
        for (const char *key : kDndKeys) {
            if (!notifications.readEntry(key, true))
                continue;
            notifications.writeEntry(key, false, KConfig::Notify);
            if (!dnd.contains(QLatin1String(key)))
                dnd << QLatin1String(key);
        }
    }
    // The lists first: a switch that is off but not listed would never come back.
    island.setValue(kSilenced, silenced);
    island.setValue(kSilencedServices, services);
    island.setValue(kDndSwitches, dnd);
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
