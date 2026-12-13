#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <qqmlintegration.h>

// Switches off Plasma's own volume/brightness box and notification popups while the island shows them.
class PlasmaSettings : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit PlasmaSettings(QObject *parent = nullptr);
    explicit PlasmaSettings(const QString &configDir, const QStringList &appDirs = {}, const QStringList &serviceDirs = {}, QObject *parent = nullptr);

    Q_INVOKABLE void setOsdEnabled(bool on);
    bool osdEnabled() const;

    // Plasma only has per-app and per-service popup switches, so every installed one is switched off,
    // and those installed later as they appear. What is switched off here is kept in the island's own
    // config, so that only that is switched back on.
    Q_INVOKABLE void setPopupsEnabled(bool on);
    // For an app none of the installed ones gave away; its first popup may still show.
    Q_INVOKABLE void hidePopupsFor(const QString &desktopEntry);
    bool popupsEnabled(const QString &desktopEntry) const;

private:
    QString file(const QString &name) const;
    QString islandConfig() const;

    QString m_dir;
    QStringList m_appDirs;
    QStringList m_serviceDirs;
    QFileSystemWatcher m_installs;
    QTimer m_rescan;
};
