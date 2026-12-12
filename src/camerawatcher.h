#pragma once

#include <QObject>
#include <QStringList>
#include <QTimer>
#include <qqmlintegration.h>

class QSocketNotifier;

// Names of programs holding a camera (/dev/video*) open. Looked for when a camera is opened, closed or
// plugged in (inotify), and every few seconds while one is in use.
class CameraWatcher : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(QStringList apps READ apps NOTIFY appsChanged)

public:
    explicit CameraWatcher(QObject *parent = nullptr);
    ~CameraWatcher() override;

    static QStringList scan(const QString &procRoot);

    bool enabled() const { return m_enabled; }
    void setEnabled(bool on);
    QStringList apps() const { return m_apps; }
    // For tests; /proc and /dev otherwise. Set before enabling.
    void setRoots(const QString &procRoot, const QString &devRoot);

Q_SIGNALS:
    void enabledChanged();
    void appsChanged();

private:
    void start();
    void stop();
    void readEvents();
    void watchCameras();
    bool hasCamera() const;
    void poll();

    QString m_procRoot = QStringLiteral("/proc");
    QString m_devRoot = QStringLiteral("/dev");
    bool m_enabled = false;
    int m_inotify = -1;
    int m_devWatch = -1;
    QSocketNotifier *m_notifier = nullptr;
    // Gathers a burst of events into one look.
    QTimer m_soon;
    QTimer m_inUse;
    QStringList m_apps;
};
