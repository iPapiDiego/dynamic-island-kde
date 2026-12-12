#include "appconfig.h"

#include <QCoreApplication>
#include <QFile>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTest>

class TestAppConfig : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
    }

    void testCreatesPrivateFile()
    {
        QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("island.conf"));
        AppConfig config(path);
        QCOMPARE(config.path(), path);
        QVERIFY(QFile::exists(path));
        QCOMPARE(QFile::permissions(path) & (QFileDevice::ReadGroup | QFileDevice::ReadOther), QFileDevice::Permissions());
    }

    void testAutostartToggle()
    {
        QTemporaryDir dir;
        AppConfig config(dir.filePath(QStringLiteral("island.conf")));
        const QString entry = AppConfig::autostartPath();
        QFile::remove(entry);
        QCOMPARE(config.autostart(), false);

        config.setAutostart(true);
        QCOMPARE(config.autostart(), true);
        QFile file(entry);
        QVERIFY(file.open(QIODevice::ReadOnly));
        QVERIFY(file.readAll().contains("Exec="));
        file.close();

        config.setAutostart(false);
        QCOMPARE(config.autostart(), false);
        QVERIFY(!QFile::exists(entry));
    }

    // Turning autostart on from a build folder must not point the session at that folder.
    void testAutostartPrefersTheInstalledBinary()
    {
        QTemporaryDir dir;
        AppConfig config(dir.filePath(QStringLiteral("island.conf")));
        const QString installed = dir.filePath(QStringLiteral("dynamic-island"));
        QFile bin(installed);
        QVERIFY(bin.open(QIODevice::WriteOnly));
        bin.close();
        QVERIFY(bin.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner));
        const QByteArray path = qgetenv("PATH");

        qputenv("PATH", dir.path().toUtf8());
        const QByteArray found = autostartEntry(config);
        QVERIFY(found.contains("\nExec=" + installed.toUtf8() + "\n"));
        QVERIFY(found.contains("\nStartupNotify=false\n"));

        qputenv("PATH", "/nonexistent");
        const QByteArray notFound = autostartEntry(config);
        qputenv("PATH", path);
        QVERIFY(notFound.contains("\nExec=" + QCoreApplication::applicationFilePath().toUtf8() + "\n"));
    }

private:
    static QByteArray autostartEntry(AppConfig &config)
    {
        config.setAutostart(false);
        config.setAutostart(true);
        QFile file(AppConfig::autostartPath());
        const QByteArray text = file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
        config.setAutostart(false);
        return text;
    }
};

QTEST_GUILESS_MAIN(TestAppConfig)
#include "tst_appconfig.moc"
