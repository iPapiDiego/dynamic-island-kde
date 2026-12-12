#include "updateswatcher.h"
#include <QFileSystemWatcher>
#include <QProcess>
#include <QStandardPaths>

UpdatesWatcher::UpdatesWatcher(QObject *parent)
: QObject(parent)
{
    m_timer.setInterval(30 * 60 * 1000);
    connect(&m_timer, &QTimer::timeout, this, &UpdatesWatcher::check);

    // Watch the rpm database for package changes (installs, upgrades, removals)
    auto *watcher = new QFileSystemWatcher(this);
    watcher->addPath(QStringLiteral("/usr/lib/sysimage/rpm"));
    // Only while the count is wanted: otherwise every install would run dnf check-upgrade for nothing.
    // An upgrade changes it once per package, so wait until it has been quiet for a few seconds.
    m_settle.setSingleShot(true);
    m_settle.setInterval(5000);
    connect(&m_settle, &QTimer::timeout, this, &UpdatesWatcher::check);
    connect(watcher, &QFileSystemWatcher::directoryChanged, this, [this] {
        if (enabled())
            m_settle.start();
    });

    connect(&m_proc, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) {
        const QByteArray out = m_proc.readAllStandardOutput();
        m_packages = status == QProcess::NormalExit && code == 100 ? parseList(out) : QVariantList();
        const int n = status == QProcess::NormalExit ? parse(code, out) : -1;
        if (n == m_count)
            Q_EMIT countChanged(); // the list may have changed with the same count
        setCount(n);
        // The database changed while that run was going, so its answer may be out of date.
        if (m_again) {
            m_again = false;
            check();
        }
    });
    connect(&m_proc, &QProcess::errorOccurred, this, [this](QProcess::ProcessError e) {
        if (e == QProcess::FailedToStart)
            setCount(-1);
    });
}

void UpdatesWatcher::setEnabled(bool on)
{
    if (on == enabled())
        return;
    if (on) {
        m_timer.start();
        check();
    } else {
        m_timer.stop();
        m_settle.stop();
        m_again = false;
        m_packages.clear();
        setCount(-1);
    }
    Q_EMIT enabledChanged();
}

void UpdatesWatcher::check()
{
    if (m_proc.state() == QProcess::NotRunning)
        m_proc.start(QStringLiteral("dnf"), {QStringLiteral("check-upgrade"), QStringLiteral("-q")});
    else
        m_again = true;
}

void UpdatesWatcher::setCount(int n)
{
    if (n != m_count) {
        m_count = n;
        Q_EMIT countChanged();
    }
}

int UpdatesWatcher::parse(int exitCode, const QByteArray &out)
{
    if (exitCode == 0)
        return 0;
    if (exitCode != 100)
        return -1;
    return parseList(out).size();
}

QVariantList UpdatesWatcher::parseList(const QByteArray &out)
{
    QVariantList list;
    for (const QByteArray &raw : out.split('\n')) {
        const QList<QByteArray> parts = raw.simplified().split(' ');
        // name.arch version repo; headers ("Upgrades", "Obsoleting packages") have one word.
        if (parts.size() != 3)
            continue;
        const QByteArray &pkg = parts.at(0);
        const qsizetype dot = pkg.lastIndexOf('.');
        list.append(QVariantMap{{QStringLiteral("name"), QString::fromUtf8(dot > 0 ? pkg.left(dot) : pkg)},
                                {QStringLiteral("from"), QString()},
                                {QStringLiteral("to"), QString::fromUtf8(parts.at(1))}});
    }
    return list;
}

QStringList UpdatesWatcher::upgradeCommand()
{
    return {QStringLiteral("sudo"), QStringLiteral("dnf"), QStringLiteral("upgrade")};
}

void UpdatesWatcher::upgrade()
{
    const QStringList cmd = upgradeCommand();
    // --hold keeps the window open to read the result.
    if (!QProcess::startDetached(QStringLiteral("konsole"), QStringList{QStringLiteral("--hold"), QStringLiteral("-e")} + cmd))
        qWarning("UpdatesWatcher: konsole could not be started");
}
