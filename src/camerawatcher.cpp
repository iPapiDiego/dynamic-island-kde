#include "camerawatcher.h"

#include <QDir>
#include <QFile>
#include <QSocketNotifier>

#include <dirent.h>
#include <fcntl.h>
#include <sys/inotify.h>
#include <unistd.h>

CameraWatcher::CameraWatcher(QObject *parent)
    : QObject(parent)
{
    m_soon.setSingleShot(true);
    // Long enough that a program only asking what the camera can do has let go of it again.
    m_soon.setInterval(500);
    connect(&m_soon, &QTimer::timeout, this, &CameraWatcher::poll);
    // A camera handed on to a child process can be let go with no event.
    m_inUse.setInterval(3000);
    connect(&m_inUse, &QTimer::timeout, this, &CameraWatcher::poll);
}

CameraWatcher::~CameraWatcher()
{
    stop();
}

void CameraWatcher::setRoots(const QString &procRoot, const QString &devRoot)
{
    m_procRoot = procRoot;
    m_devRoot = devRoot;
}

void CameraWatcher::setEnabled(bool on)
{
    if (on == m_enabled)
        return;
    m_enabled = on;
    if (on) {
        start();
    } else {
        stop();
        if (!m_apps.isEmpty()) {
            m_apps.clear();
            Q_EMIT appsChanged();
        }
    }
    Q_EMIT enabledChanged();
}

void CameraWatcher::start()
{
    m_inotify = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
    if (m_inotify < 0) {
        qWarning("CameraWatcher: no inotify");
        return;
    }
    // IN_ATTRIB: udev grants access to a new node a moment after making it.
    m_devWatch = inotify_add_watch(m_inotify, QFile::encodeName(m_devRoot).constData(), IN_CREATE | IN_ATTRIB | IN_DELETE);
    m_notifier = new QSocketNotifier(m_inotify, QSocketNotifier::Read, this);
    connect(m_notifier, &QSocketNotifier::activated, this, &CameraWatcher::readEvents);
    watchCameras();
    poll();
}

void CameraWatcher::stop()
{
    m_soon.stop();
    m_inUse.stop();
    delete m_notifier;
    m_notifier = nullptr;
    if (m_inotify >= 0)
        close(m_inotify);
    m_inotify = -1;
}

bool CameraWatcher::hasCamera() const
{
    return !QDir(m_devRoot).entryList({QStringLiteral("video*")}, QDir::Files | QDir::System).isEmpty();
}

void CameraWatcher::watchCameras()
{
    const QDir dev(m_devRoot);
    // Watching a node again just returns the watch it already has.
    for (const QString &name : dev.entryList({QStringLiteral("video*")}, QDir::Files | QDir::System))
        inotify_add_watch(m_inotify, QFile::encodeName(dev.filePath(name)).constData(), IN_OPEN | IN_CLOSE);
}

void CameraWatcher::readEvents()
{
    alignas(inotify_event) char buffer[4096];
    bool camera = false;
    ssize_t length;
    while ((length = read(m_inotify, buffer, sizeof buffer)) > 0) {
        for (ssize_t at = 0; at < length;) {
            const auto *event = reinterpret_cast<const inotify_event *>(buffer + at);
            // In /dev only the video nodes matter; every other watch is on one.
            if (event->wd != m_devWatch || (event->len > 0 && qstrncmp(event->name, "video", 5) == 0))
                camera = true;
            at += sizeof(inotify_event) + event->len;
        }
    }
    if (!camera)
        return;
    watchCameras();
    if (!m_soon.isActive())
        m_soon.start();
}

void CameraWatcher::poll()
{
    const QStringList found = hasCamera() ? scan(m_procRoot) : QStringList();
    if (found.isEmpty())
        m_inUse.stop();
    else if (!m_inUse.isActive())
        m_inUse.start();
    if (found != m_apps) {
        m_apps = found;
        Q_EMIT appsChanged();
    }
}

QStringList CameraWatcher::scan(const QString &procRoot)
{
    // Plain readdir/readlink: QDir and QFileInfo over every fd of every process cost ~0.2 s per pass.
    QStringList names;
    const QByteArray root = QFile::encodeName(procRoot);
    DIR *proc = opendir(root.constData());
    if (!proc)
        return names;
    while (const dirent *p = readdir(proc)) {
        if (p->d_name[0] < '0' || p->d_name[0] > '9')
            continue;
        const QByteArray pidDir = root + '/' + p->d_name;
        const QByteArray fdDir = pidDir + "/fd";
        // Other users' processes aren't readable; that's fine, the camera user is ours.
        DIR *fds = opendir(fdDir.constData());
        if (!fds)
            continue;
        bool camera = false;
        char target[64];
        while (const dirent *fd = readdir(fds)) {
            const ssize_t n = readlinkat(dirfd(fds), fd->d_name, target, sizeof target - 1);
            if (n >= 10 && qstrncmp(target, "/dev/video", 10) == 0) {
                camera = true;
                break;
            }
        }
        closedir(fds);
        if (!camera)
            continue;
        QFile comm(QFile::decodeName(pidDir + "/comm"));
        if (comm.open(QIODevice::ReadOnly)) {
            const QString name = QString::fromUtf8(comm.readAll()).trimmed();
            if (!names.contains(name))
                names.append(name);
        }
    }
    closedir(proc);
    names.sort();
    return names;
}
