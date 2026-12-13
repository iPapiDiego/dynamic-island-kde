#include "bluetoothwatcher.h"
#include "camerawatcher.h"
#include "capslockwatcher.h"
#include "fullscreenwatcher.h"
#include "inputregion.h"
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include "jobwatcher.h"
#include "notificationwatcher.h"
#include "plasmasettings.h"
#include "updateswatcher.h"
#include "windowactivator.h"

#include <KConfig>
#include <KConfigGroup>
#include <QDir>
#include <QStandardPaths>
#include <QSignalSpy>
#include <dbus/dbus.h>
#include <QFile>
#include <QTemporaryDir>
#include <QTest>

namespace
{
DBusMessage *jobUpdate()
{
    DBusMessage *m = dbus_message_new_method_call(nullptr, "/org/kde/notificationmanager/jobs/JobView_3", "org.kde.JobViewV3", "update");
    dbus_message_set_sender(m, ":1.131");
    DBusMessageIter it, dict;
    dbus_message_iter_init_append(m, &it);
    dbus_message_iter_open_container(&it, DBUS_TYPE_ARRAY, "{sv}", &dict);
    auto add = [&](const char *key, int type, const char *sig, const void *value) {
        DBusMessageIter entry, variant;
        dbus_message_iter_open_container(&dict, DBUS_TYPE_DICT_ENTRY, nullptr, &entry);
        dbus_message_iter_append_basic(&entry, DBUS_TYPE_STRING, &key);
        dbus_message_iter_open_container(&entry, DBUS_TYPE_VARIANT, sig, &variant);
        dbus_message_iter_append_basic(&variant, type, value);
        dbus_message_iter_close_container(&entry, &variant);
        dbus_message_iter_close_container(&dict, &entry);
    };
    const char *title = "Copying";
    const char *dest = "/home/alnyz/Downloads/big.bin";
    const dbus_uint32_t percent = 64;
    const dbus_uint64_t total = 2147483648ULL;
    add("title", DBUS_TYPE_STRING, "s", &title);
    add("percent", DBUS_TYPE_UINT32, "u", &percent);
    add("totalBytes", DBUS_TYPE_UINT64, "t", &total);
    add("descriptionValue2", DBUS_TYPE_STRING, "s", &dest);
    dbus_message_iter_close_container(&it, &dict);
    return m;
}

DBusMessage *ownerChanged(const char *name, const char *newOwner)
{
    DBusMessage *m = dbus_message_new_signal("/org/freedesktop/DBus", "org.freedesktop.DBus", "NameOwnerChanged");
    dbus_message_set_sender(m, "org.freedesktop.DBus");
    dbus_message_append_args(m, DBUS_TYPE_STRING, &name, DBUS_TYPE_STRING, &name, DBUS_TYPE_STRING, &newOwner, DBUS_TYPE_INVALID);
    return m;
}

void writeFile(const QString &path, const QByteArray &content)
{
    QFile file(path);
    QVERIFY(file.open(QIODevice::WriteOnly));
    file.write(content);
}
}

// KWin's script loader. It answers with a script number that may already belong to another script.
class FakeKWinScripting : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.kwin.Scripting")

public:
    QStringList calls;

public Q_SLOTS:
    Q_SCRIPTABLE int loadScript(const QString &, const QString &) { calls << QStringLiteral("load"); return 3; }
    Q_SCRIPTABLE bool unloadScript(const QString &) { return true; }
    Q_SCRIPTABLE void start() { calls << QStringLiteral("start"); }
};

class TestWatchers : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testNotificationDescribe()
    {
        const QVariantMap n = NotificationWatcher::describe(QStringLiteral("Discord"), QString(), QStringLiteral(" Rizky "),
                                                            QStringLiteral("jadi <b>besok</b>\njam 10"), {{QStringLiteral("desktop-entry"), QStringLiteral("discord")}});
        QCOMPARE(n.value(QStringLiteral("title")).toString(), QStringLiteral("Rizky"));
        QCOMPARE(n.value(QStringLiteral("body")).toString(), QStringLiteral("jadi besok jam 10"));
        QCOMPARE(n.value(QStringLiteral("icon")).toString(), QStringLiteral("discord"));
        QCOMPARE(n.value(QStringLiteral("desktopEntry")).toString(), QStringLiteral("discord"));

        const QVariantMap path = NotificationWatcher::describe(QStringLiteral("x"), QStringLiteral("/tmp/a.png"), QStringLiteral("t"), QString(), {});
        QCOMPARE(path.value(QStringLiteral("icon")).toString(), QStringLiteral("file:///tmp/a.png"));
        QVERIFY(NotificationWatcher::describe(QStringLiteral("x"), QString(), QStringLiteral(" "), QString(), {}).isEmpty());
    }

    // A Notify call as Telegram would send it, with the given actions list.
    static DBusMessage *notifyWithActions(const QStringList &actionList)
    {
        DBusMessage *m = dbus_message_new_method_call("org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "Notify");
        dbus_message_set_sender(m, ":1.42");
        dbus_message_set_serial(m, 17);
        const char *app = "Telegram", *icon = "", *summary = "Rina", *body = "hi";
        const dbus_uint32_t replaces = 0;
        const dbus_int32_t timeout = -1;
        DBusMessageIter it, actions, hints;
        dbus_message_iter_init_append(m, &it);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_STRING, &app);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_UINT32, &replaces);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_STRING, &icon);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_STRING, &summary);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_STRING, &body);
        dbus_message_iter_open_container(&it, DBUS_TYPE_ARRAY, "s", &actions);
        QList<QByteArray> keep;
        for (const QString &a : actionList) {
            keep << a.toUtf8();
            const char *s = keep.last().constData();
            dbus_message_iter_append_basic(&actions, DBUS_TYPE_STRING, &s);
        }
        dbus_message_iter_close_container(&it, &actions);
        dbus_message_iter_open_container(&it, DBUS_TYPE_ARRAY, "{sv}", &hints);
        dbus_message_iter_close_container(&it, &hints);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_INT32, &timeout);
        return m;
    }

    void notificationButtons()
    {
        const QVariantList b = NotificationWatcher::buttons({QStringLiteral("default"), QStringLiteral("Open"), QStringLiteral("mark"), QStringLiteral("Mark as read"),
                                                             QStringLiteral("inline-reply"), QStringLiteral("Reply"), QStringLiteral("x"), QStringLiteral(" "),
                                                             QStringLiteral("a"), QStringLiteral("A"), QStringLiteral("b"), QStringLiteral("B"), QStringLiteral("c"), QStringLiteral("C")});
        QCOMPARE(b.size(), 3);
        QCOMPARE(b.at(0).toMap().value(QStringLiteral("key")).toString(), QStringLiteral("mark"));
        QCOMPARE(b.at(0).toMap().value(QStringLiteral("label")).toString(), QStringLiteral("Mark as read"));
        QCOMPARE(b.at(1).toMap().value(QStringLiteral("key")).toString(), QStringLiteral("a"));
        QCOMPARE(b.at(2).toMap().value(QStringLiteral("key")).toString(), QStringLiteral("b"));
        QVERIFY(NotificationWatcher::buttons({}).isEmpty());
        QVERIFY(NotificationWatcher::buttons({QStringLiteral("odd")}).isEmpty());
    }

    void notificationWithActionsWaitsForId()
    {
        NotificationWatcher watcher;
        QSignalSpy notified(&watcher, &NotificationWatcher::notified);
        DBusMessage *call = notifyWithActions({QStringLiteral("default"), QStringLiteral("Open"), QStringLiteral("mark"), QStringLiteral("Mark as read")});
        watcher.handle(call);
        QCOMPARE(notified.count(), 0);

        DBusMessage *reply = dbus_message_new_method_return(call);
        const dbus_uint32_t id = 99;
        dbus_message_append_args(reply, DBUS_TYPE_UINT32, &id, DBUS_TYPE_INVALID);
        watcher.handle(reply);
        QCOMPARE(notified.count(), 1);
        const QVariantMap n = notified.first().first().toMap();
        QCOMPARE(n.value(QStringLiteral("serverId")).toUInt(), 99u);
        QCOMPARE(n.value(QStringLiteral("hasDefault")).toBool(), true);
        QCOMPARE(n.value(QStringLiteral("buttons")).toList().size(), 1);
        QCOMPARE(n.value(QStringLiteral("title")).toString(), QStringLiteral("Rina"));
        // The fallback timer must not send it a second time.
        QTest::qWait(400);
        QCOMPARE(notified.count(), 1);
        dbus_message_unref(reply);
        dbus_message_unref(call);
    }

    void notificationWithActionsShowsWithoutReply()
    {
        NotificationWatcher watcher;
        QSignalSpy notified(&watcher, &NotificationWatcher::notified);
        DBusMessage *call = notifyWithActions({QStringLiteral("mark"), QStringLiteral("Mark as read")});
        watcher.handle(call);
        QCOMPARE(notified.count(), 0);
        QTRY_COMPARE_WITH_TIMEOUT(notified.count(), 1, 1000);
        const QVariantMap n = notified.first().first().toMap();
        QVERIFY(!n.contains(QStringLiteral("serverId")));
        QVERIFY(!n.contains(QStringLiteral("buttons")));
        dbus_message_unref(call);
    }

    void notificationWithoutActionsIsImmediate()
    {
        NotificationWatcher watcher;
        QSignalSpy notified(&watcher, &NotificationWatcher::notified);
        DBusMessage *call = notifyWithActions({});
        watcher.handle(call);
        QCOMPARE(notified.count(), 1);
        // An unrelated reply is ignored.
        DBusMessage *reply = dbus_message_new_method_return(call);
        watcher.handle(reply);
        QCOMPARE(notified.count(), 1);
        dbus_message_unref(reply);
        dbus_message_unref(call);
    }

    void testNotifyReplaces()
    {
        DBusMessage *m = dbus_message_new_method_call(nullptr, "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "Notify");
        const char *app = "Telegram", *icon = "", *summary = "Rina", *body = "hi";
        const dbus_uint32_t replaces = 7;
        const dbus_int32_t timeout = -1;
        DBusMessageIter it, actions, hints;
        dbus_message_iter_init_append(m, &it);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_STRING, &app);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_UINT32, &replaces);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_STRING, &icon);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_STRING, &summary);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_STRING, &body);
        dbus_message_iter_open_container(&it, DBUS_TYPE_ARRAY, "s", &actions);
        dbus_message_iter_close_container(&it, &actions);
        dbus_message_iter_open_container(&it, DBUS_TYPE_ARRAY, "{sv}", &hints);
        {
            DBusMessageIter entry, variant;
            const char *key = "urgency";
            const unsigned char critical = 2;
            dbus_message_iter_open_container(&hints, DBUS_TYPE_DICT_ENTRY, nullptr, &entry);
            dbus_message_iter_append_basic(&entry, DBUS_TYPE_STRING, &key);
            dbus_message_iter_open_container(&entry, DBUS_TYPE_VARIANT, "y", &variant);
            dbus_message_iter_append_basic(&variant, DBUS_TYPE_BYTE, &critical);
            dbus_message_iter_close_container(&entry, &variant);
            dbus_message_iter_close_container(&hints, &entry);
        }
        dbus_message_iter_close_container(&it, &hints);
        dbus_message_iter_append_basic(&it, DBUS_TYPE_INT32, &timeout);

        NotificationWatcher watcher;
        QSignalSpy notified(&watcher, &NotificationWatcher::notified);
        watcher.handle(m);
        QCOMPARE(notified.count(), 1);
        QCOMPARE(notified.first().first().toMap().value(QStringLiteral("replaces")).toInt(), 7);
        QCOMPARE(notified.first().first().toMap().value(QStringLiteral("urgency")).toInt(), 2);
        dbus_message_unref(m);
    }

    void fullScreenWatcher()
    {
        FullScreenWatcher w;
        w.setScreenName(QStringLiteral("eDP-1"));
        QSignalSpy switched(&w, &FullScreenWatcher::switched);
        w.reportActivated(QStringLiteral("eDP-1"), true, QStringLiteral("steam_app_1"));
        QVERIFY(w.active());
        QCOMPARE(switched.count(), 1);
        w.reportActivated(QString(), false, QString());
        QVERIFY(w.active());
        w.reportActivated(QStringLiteral("eDP-1"), false, QStringLiteral("dynamic-island"));
        QVERIFY(w.active());
        QCOMPARE(switched.count(), 1);
        w.reportFullScreen(QStringLiteral("eDP-1"), false);
        QVERIFY(!w.active());
        QCOMPARE(switched.count(), 1);
        w.reportActivated(QStringLiteral("HDMI-A-1"), true, QStringLiteral("mpv"));
        QVERIFY(!w.active());
        QCOMPARE(switched.count(), 2);
    }

    void emptyInputRegionStaysSmall()
    {
        // An empty mask means "no mask" on Wayland: the whole window would take clicks.
        QCOMPARE(InputRegion::maskRect(QRectF(380, 0, 120, 0)), QRect(380, 0, 1, 1));
        QCOMPARE(InputRegion::maskRect(QRectF(300, 0, 300.4, 32)), QRect(300, 0, 301, 32));
    }

    void connectedBluetoothDevices()
    {
        BluezObjects objects;
        BluezInterfaces earbuds;
        earbuds.insert(QStringLiteral("org.bluez.Device1"), {{QStringLiteral("Alias"), QStringLiteral("Noise Earbuds")},
                                                             {QStringLiteral("Icon"), QStringLiteral("audio-headset")},
                                                             {QStringLiteral("Connected"), true}});
        earbuds.insert(QStringLiteral("org.bluez.Battery1"), {{QStringLiteral("Percentage"), QVariant::fromValue<uchar>(12)}});
        objects.insert(QDBusObjectPath(QStringLiteral("/org/bluez/hci0/dev_A")), earbuds);
        BluezInterfaces mouse;
        mouse.insert(QStringLiteral("org.bluez.Device1"), {{QStringLiteral("Alias"), QStringLiteral("Mouse")},
                                                           {QStringLiteral("Icon"), QStringLiteral("input-mouse")},
                                                           {QStringLiteral("Connected"), true}});
        objects.insert(QDBusObjectPath(QStringLiteral("/org/bluez/hci0/dev_B")), mouse);
        BluezInterfaces speaker;
        speaker.insert(QStringLiteral("org.bluez.Device1"), {{QStringLiteral("Alias"), QStringLiteral("JBL Go 3")}, {QStringLiteral("Connected"), false}});
        objects.insert(QDBusObjectPath(QStringLiteral("/org/bluez/hci0/dev_C")), speaker);
        BluezInterfaces adapter;
        adapter.insert(QStringLiteral("org.bluez.Adapter1"), {{QStringLiteral("Alias"), QStringLiteral("anu-pc")}});
        objects.insert(QDBusObjectPath(QStringLiteral("/org/bluez/hci0")), adapter);

        const QVariantList list = BluetoothWatcher::connectedDevices(objects);
        QCOMPARE(list.size(), 2);
        // By name: Mouse, then Noise Earbuds.
        QCOMPARE(list.at(0).toMap().value(QStringLiteral("name")).toString(), QStringLiteral("Mouse"));
        QCOMPARE(list.at(0).toMap().value(QStringLiteral("battery")).toInt(), -1);
        QCOMPARE(list.at(1).toMap().value(QStringLiteral("name")).toString(), QStringLiteral("Noise Earbuds"));
        QCOMPARE(list.at(1).toMap().value(QStringLiteral("battery")).toInt(), 12);
        QCOMPARE(list.at(1).toMap().value(QStringLiteral("path")).toString(), QStringLiteral("/org/bluez/hci0/dev_A"));
        QVERIFY(!list.at(1).toMap().contains(QStringLiteral("connected")));
    }

    void blurRegionIsRounded()
    {
        const QRegion r = InputRegion::roundedRegion(QRectF(10, 0, 200, 40), 20);
        QVERIFY(r.contains(QPoint(110, 20)));
        // The corners are cut away.
        QVERIFY(!r.contains(QPoint(11, 1)));
        QVERIFY(!r.contains(QPoint(208, 38)));
        QVERIFY(r.boundingRect().width() <= 201);
        QVERIFY(InputRegion::roundedRegion(QRectF(0, 0, 0, 0), 10).isEmpty());
    }

    void fullScreenWatcherWithoutServiceLoadsNothing()
    {
        // Another instance (here: the test) already owns the name, so this one must neither load
        // nor, on destruction, unload the other instance's KWin script.
        // The name is taken on a second connection: on the watcher's own connection D-Bus would
        // answer "already yours" and the watcher would load its script into the real KWin.
        // If a real island is running it already owns the name, which tests the same thing.
        auto other = QDBusConnection::connectToBus(QDBusConnection::SessionBus, QStringLiteral("tst_watchers_other"));
        QVERIFY(other.isConnected());
        const bool mine = other.registerService(QStringLiteral("io.github.alnyz.DynamicIsland"));
        {
            FullScreenWatcher w;
            w.setEnabled(true);
            QVERIFY(!w.loaded());
        }
        if (mine)
            other.unregisterService(QStringLiteral("io.github.alnyz.DynamicIsland"));
        QDBusConnection::disconnectFromBus(QStringLiteral("tst_watchers_other"));
    }

    // KWin numbers a script by how many are loaded, so after one is removed the next can get a number
    // that is taken: running it by number runs someone else's, and ours stays loaded and silent.
    void kwinScriptsAreStartedWhateverTheirNumber()
    {
        if (!qEnvironmentVariableIsSet("ISLAND_PRIVATE_BUS"))
            QSKIP("needs a private session bus");
        QStandardPaths::setTestModeEnabled(true);
        auto bus = QDBusConnection::sessionBus();
        FakeKWinScripting kwin;
        QVERIFY(bus.registerService(QStringLiteral("org.kde.KWin")));
        QVERIFY(bus.registerObject(QStringLiteral("/Scripting"), &kwin, QDBusConnection::ExportScriptableSlots));
        QVERIFY(bus.registerService(QStringLiteral("io.github.alnyz.DynamicIsland")));

        FullScreenWatcher watcher;
        watcher.setEnabled(true);
        QCOMPARE(kwin.calls, (QStringList{QStringLiteral("load"), QStringLiteral("start")}));
        watcher.setEnabled(false);

        kwin.calls.clear();
        WindowActivator activator;
        activator.activate(QStringLiteral("org.kde.dolphin"), QString(), false);
        QTRY_COMPARE(kwin.calls, (QStringList{QStringLiteral("load"), QStringLiteral("start")}));

        bus.unregisterObject(QStringLiteral("/Scripting"));
        bus.unregisterService(QStringLiteral("org.kde.KWin"));
        bus.unregisterService(QStringLiteral("io.github.alnyz.DynamicIsland"));
    }

    // The name is main.cpp's, which keeps a second island out: the watcher may use it, never take or drop it.
    void fullScreenWatcherLeavesTheNameAlone()
    {
        // Loading the script here would replace the real island's in KWin.
        if (!qEnvironmentVariableIsSet("ISLAND_PRIVATE_BUS"))
            QSKIP("needs a private session bus");
        const QString name = QStringLiteral("io.github.alnyz.DynamicIsland");
        auto bus = QDBusConnection::sessionBus();
        {
            FullScreenWatcher w;
            w.setEnabled(true);
            QVERIFY(!w.loaded());
            QVERIFY(!bus.interface()->isServiceRegistered(name));
        }
        QVERIFY(bus.registerService(name));
        {
            FullScreenWatcher w;
            w.setEnabled(true);
            QVERIFY(w.loaded());
            w.setEnabled(false);
        }
        QCOMPARE(bus.interface()->serviceOwner(name).value(), bus.baseService());
        bus.unregisterService(name);
    }

    void notificationUrgency()
    {
        const QVariantMap critical = NotificationWatcher::describe(QStringLiteral("x"), QString(), QStringLiteral("t"), QString(), {{QStringLiteral("urgency"), 2}});
        QCOMPARE(critical.value(QStringLiteral("urgency")).toInt(), 2);
        const QVariantMap plain = NotificationWatcher::describe(QStringLiteral("x"), QString(), QStringLiteral("t"), QString(), {});
        QCOMPARE(plain.value(QStringLiteral("urgency")).toInt(), 1);
    }

    void testBluetoothDescribe()
    {
        const QVariantMap d = BluetoothWatcher::describe({{QStringLiteral("Alias"), QStringLiteral("Galaxy Buds2")}, {QStringLiteral("Icon"), QStringLiteral("audio-headset")}},
                                                         {{QStringLiteral("Percentage"), 82}}, true);
        QCOMPARE(d.value(QStringLiteral("name")).toString(), QStringLiteral("Galaxy Buds2"));
        QCOMPARE(d.value(QStringLiteral("icon")).toString(), QStringLiteral("audio-headset"));
        QCOMPARE(d.value(QStringLiteral("battery")).toInt(), 82);
        QCOMPARE(BluetoothWatcher::describe({{QStringLiteral("Name"), QStringLiteral("Mouse")}}, {}, false).value(QStringLiteral("battery")).toInt(), -1);
    }

    void testPlasmaSettings()
    {
        QTemporaryDir dir;
        writeFile(dir.filePath(QStringLiteral("plasmanotifyrc")),
                  "[Applications][discord]\nSeen=true\n\n[Applications][brave-browser]\nSeen=true\n\n[Applications][vlc]\nShowPopups=false\n");
        PlasmaSettings s(dir.path());

        s.setOsdEnabled(false);
        QCOMPARE(s.osdEnabled(), false);
        s.setOsdEnabled(true);
        QCOMPARE(s.osdEnabled(), true);

        s.setPopupsEnabled(false);
        QCOMPARE(s.popupsEnabled(QStringLiteral("discord")), false);
        QCOMPARE(s.popupsEnabled(QStringLiteral("brave-browser")), false);
        s.hidePopupsFor(QStringLiteral("org.telegram.desktop"));
        s.hidePopupsFor(QStringLiteral("vlc"));
        QCOMPARE(s.popupsEnabled(QStringLiteral("org.telegram.desktop")), false);
        // Every start silences again; what it silenced before must not be forgotten.
        s.setPopupsEnabled(false);

        // The next run of the island gives back only what the island took.
        PlasmaSettings later(dir.path());
        later.setPopupsEnabled(true);
        QCOMPARE(later.popupsEnabled(QStringLiteral("discord")), true);
        QCOMPARE(later.popupsEnabled(QStringLiteral("brave-browser")), true);
        QCOMPARE(later.popupsEnabled(QStringLiteral("org.telegram.desktop")), true);
        QCOMPARE(later.popupsEnabled(QStringLiteral("vlc")), false);
    }

    // Versions before the list silenced every app and kept no record: an island that has run before
    // (tourSeen) takes those as its own, once.
    void plasmaPopupsSilencedByAnOlderVersion()
    {
        QTemporaryDir dir;
        writeFile(dir.filePath(QStringLiteral("plasmanotifyrc")), "[Applications][discord]\nShowPopups=false\n");
        writeFile(dir.filePath(QStringLiteral("dynamic-island.conf")), "[behaviour]\ntourSeen=true\n");
        PlasmaSettings s(dir.path());
        s.setPopupsEnabled(false);
        s.setPopupsEnabled(true);
        QCOMPARE(s.popupsEnabled(QStringLiteral("discord")), true);

        // With the list in place, a switch the user turns off later is theirs.
        writeFile(dir.filePath(QStringLiteral("plasmanotifyrc")), "[Applications][discord]\nShowPopups=false\n");
        s.setPopupsEnabled(false);
        s.setPopupsEnabled(true);
        QCOMPARE(s.popupsEnabled(QStringLiteral("discord")), false);
    }

    // Plasma shows a new app's first popup unless it is already switched off, so every installed app
    // and notification service is, and do-not-disturb's critical popups too.
    void plasmaPopupsOffForEverythingInstalled()
    {
        QTemporaryDir dir;
        const QString apps = dir.filePath(QStringLiteral("applications"));
        const QString services = dir.filePath(QStringLiteral("knotifications6"));
        QVERIFY(QDir().mkpath(apps + QStringLiteral("/kde")) && QDir().mkpath(services));
        writeFile(apps + QStringLiteral("/org.kde.Dolphin.desktop"), "[Desktop Entry]\n");
        writeFile(apps + QStringLiteral("/kde/nested.desktop"), "[Desktop Entry]\n");
        writeFile(services + QStringLiteral("/libnotificationmanager.notifyrc"), "[Global]\n");
        const QString rcPath = dir.filePath(QStringLiteral("plasmanotifyrc"));
        writeFile(rcPath, "[Applications][discord]\nSeen=true\n\n[Applications][vlc]\nShowPopups=false\n\n[Notifications]\nPopupPosition=TopRight\n");
        const auto value = [&](const QStringList &groups, const char *key) {
            KConfig rc(rcPath, KConfig::NoGlobals);
            KConfigGroup group = rc.group(groups.first());
            for (const QString &name : groups.mid(1))
                group = group.group(name);
            return group.readEntry(key, QStringLiteral("unset"));
        };
        const QString off = QStringLiteral("false"), unset = QStringLiteral("unset");

        PlasmaSettings s(dir.path(), {apps}, {services});
        s.setPopupsEnabled(false);
        for (const auto &name : {"org.kde.Dolphin", "nested", "discord", "@other"})
            QCOMPARE(value({QStringLiteral("Applications"), QString::fromLatin1(name)}, "ShowPopups"), off);
        QCOMPARE(value({QStringLiteral("Services"), QStringLiteral("libnotificationmanager")}, "ShowPopups"), off);
        QCOMPARE(value({QStringLiteral("Notifications")}, "CriticalInDndMode"), off);
        QCOMPARE(value({QStringLiteral("Notifications")}, "LowPriorityPopups"), off);

        PlasmaSettings later(dir.path(), {apps}, {services});
        later.setPopupsEnabled(true);
        for (const auto &name : {"org.kde.Dolphin", "nested", "discord", "@other"})
            QCOMPARE(value({QStringLiteral("Applications"), QString::fromLatin1(name)}, "ShowPopups"), unset);
        QCOMPARE(value({QStringLiteral("Applications"), QStringLiteral("vlc")}, "ShowPopups"), off);
        QCOMPARE(value({QStringLiteral("Services"), QStringLiteral("libnotificationmanager")}, "ShowPopups"), unset);
        QCOMPARE(value({QStringLiteral("Notifications")}, "CriticalInDndMode"), unset);
        QCOMPARE(value({QStringLiteral("Notifications")}, "LowPriorityPopups"), unset);
        QCOMPARE(value({QStringLiteral("Notifications")}, "PopupPosition"), QStringLiteral("TopRight"));
    }

    // Do-not-disturb switches the user had already turned off stay off.
    void plasmaDndSwitchesOfTheUserStay()
    {
        QTemporaryDir dir;
        const QString rcPath = dir.filePath(QStringLiteral("plasmanotifyrc"));
        writeFile(rcPath, "[Notifications]\nCriticalInDndMode=false\n");
        PlasmaSettings s(dir.path());
        s.setPopupsEnabled(false);
        s.setPopupsEnabled(true);
        KConfig rc(rcPath, KConfig::NoGlobals);
        QCOMPARE(rc.group(QStringLiteral("Notifications")).readEntry("CriticalInDndMode", true), false);
        QCOMPARE(rc.group(QStringLiteral("Notifications")).readEntry("LowPriorityPopups", true), true);
    }

    void plasmaPopupsOffForAnAppInstalledLater()
    {
        QTemporaryDir dir;
        const QString apps = dir.filePath(QStringLiteral("applications"));
        QVERIFY(QDir().mkpath(apps));
        PlasmaSettings s(dir.path(), {apps});
        s.setPopupsEnabled(false);
        writeFile(apps + QStringLiteral("/com.example.New.desktop"), "[Desktop Entry]\n");
        QTRY_VERIFY(!s.popupsEnabled(QStringLiteral("com.example.New")));
        // Once Plasma's popups are back on, nothing is silenced behind the user's back.
        s.setPopupsEnabled(true);
        writeFile(apps + QStringLiteral("/com.example.Later.desktop"), "[Desktop Entry]\n");
        QTest::qWait(1500);
        QVERIFY(s.popupsEnabled(QStringLiteral("com.example.Later")));
    }

    void notificationWatcherSaysWhetherItMonitors()
    {
        NotificationWatcher watcher;
        QVERIFY(watcher.property("active").toBool());
    }

    void testJobReadProps()
    {
        DBusMessage *m = jobUpdate();
        const QVariantMap p = JobWatcher::readProps(m);
        QCOMPARE(p.value(QStringLiteral("title")).toString(), QStringLiteral("Copying"));
        QCOMPARE(p.value(QStringLiteral("percent")).toLongLong(), 64);
        QCOMPARE(p.value(QStringLiteral("totalBytes")).toLongLong(), 2147483648LL);
        QCOMPARE(p.value(QStringLiteral("descriptionValue2")).toString(), QStringLiteral("/home/alnyz/Downloads/big.bin"));
        dbus_message_unref(m);
    }

    void testJobKey()
    {
        DBusMessage *m = jobUpdate();
        QCOMPARE(JobWatcher::key(m), QStringLiteral(":1.131 /org/kde/notificationmanager/jobs/JobView_3"));
        dbus_message_unref(m);
    }

    void testOwnerGone()
    {
        JobWatcher w;
        QSignalSpy gone(&w, &JobWatcher::ownerGone);
        DBusMessage *left = ownerChanged(":1.131", "");
        DBusMessage *moved = ownerChanged(":1.140", ":1.140");
        w.handle(left);
        w.handle(moved);
        QCOMPARE(gone.count(), 1);
        QCOMPARE(gone.first().first().toString(), QStringLiteral(":1.131"));
        dbus_message_unref(left);
        dbus_message_unref(moved);
    }

    void testCameraScan()
    {
        QTemporaryDir proc;
        auto fakeProcess = [&](const QString &pid, const QString &comm, const QString &target) {
            QDir(proc.path()).mkpath(pid + QStringLiteral("/fd"));
            QFile f(proc.filePath(pid + QStringLiteral("/comm")));
            QVERIFY(f.open(QIODevice::WriteOnly));
            f.write(comm.toUtf8() + "\n");
            f.close();
            QVERIFY(QFile::link(target, proc.filePath(pid + QStringLiteral("/fd/3"))));
        };
        fakeProcess(QStringLiteral("100"), QStringLiteral("brave"), QStringLiteral("/dev/video0"));
        fakeProcess(QStringLiteral("200"), QStringLiteral("konsole"), QStringLiteral("/dev/pts/1"));
        QCOMPARE(CameraWatcher::scan(proc.path()), QStringList{QStringLiteral("brave")});
    }

    void testLockAlertsOnlyForKeyPresses()
    {
        CapsLockWatcher watcher;
        QSignalSpy caps(&watcher, &CapsLockWatcher::capsLockPressed);
        QSignalSpy num(&watcher, &CapsLockWatcher::numLockPressed);
        QTest::qWait(700);
        // The keyboard's state arrives whether or not the alerts are on.
        Q_EMIT watcher.m_keys.keyLocked(Qt::Key_NumLock, true);
        QCOMPARE(watcher.numLock(), false);
        // Num Lock already on: switching the alerts on or off says nothing about the key.
        watcher.setEnabled(true);
        QCOMPARE(watcher.numLock(), true);
        watcher.setEnabled(false);
        QCOMPARE(watcher.numLock(), false);
        watcher.setEnabled(true);
        QCOMPARE(num.count(), 0);

        Q_EMIT watcher.m_keys.keyLocked(Qt::Key_NumLock, false);
        Q_EMIT watcher.m_keys.keyLocked(Qt::Key_NumLock, false);
        QCOMPARE(num.count(), 1);
        QCOMPARE(watcher.numLock(), false);
        Q_EMIT watcher.m_keys.keyLocked(Qt::Key_ScrollLock, true);
        QCOMPARE(caps.count(), 0);
        Q_EMIT watcher.m_keys.keyLocked(Qt::Key_CapsLock, true);
        QCOMPARE(caps.count(), 1);
        QCOMPARE(watcher.on(), true);
    }

    // A key already locked when the island starts is reported a moment later: that is not a press.
    void testLockStateAtStartupIsNotAKeyPress()
    {
        CapsLockWatcher watcher;
        watcher.setEnabled(true);
        QSignalSpy caps(&watcher, &CapsLockWatcher::capsLockPressed);
        Q_EMIT watcher.m_keys.keyLocked(Qt::Key_CapsLock, true);
        QCOMPARE(watcher.on(), true);
        QCOMPARE(caps.count(), 0);
        // From then on it is: the first one switches it off.
        QTest::qWait(700);
        Q_EMIT watcher.m_keys.keyLocked(Qt::Key_CapsLock, false);
        QCOMPARE(watcher.on(), false);
        QCOMPARE(caps.count(), 1);
    }

    void testCameraWatchesDeviceEvents()
    {
        QTemporaryDir proc, dev;
        auto fakeUser = [&](const QString &pid, const QString &comm) {
            QDir(proc.path()).mkpath(pid + QStringLiteral("/fd"));
            writeFile(proc.filePath(pid + QStringLiteral("/comm")), comm.toUtf8() + "\n");
            QVERIFY(QFile::link(QStringLiteral("/dev/video0"), proc.filePath(pid + QStringLiteral("/fd/3"))));
        };
        const QString node = dev.filePath(QStringLiteral("video0"));
        const auto openNode = [&] {
            QFile f(node);
            QVERIFY(f.open(QIODevice::ReadOnly));
        };
        fakeUser(QStringLiteral("100"), QStringLiteral("brave"));
        CameraWatcher watcher;
        watcher.setRoots(proc.path(), dev.path());
        watcher.setEnabled(true);
        // No camera on the machine: nothing is scanned.
        QTest::qWait(500);
        QVERIFY(watcher.apps().isEmpty());

        // Plugged in. Well inside the old three-second poll.
        writeFile(node, "");
        QTRY_COMPARE_WITH_TIMEOUT(watcher.apps(), QStringList{QStringLiteral("brave")}, 1000);
        QVERIFY(QFile::remove(proc.filePath(QStringLiteral("100/fd/3"))));
        openNode();
        QTRY_VERIFY_WITH_TIMEOUT(watcher.apps().isEmpty(), 1000);
        // Opening the device is what wakes it: nothing is looked for in between.
        fakeUser(QStringLiteral("200"), QStringLiteral("zoom"));
        QTest::qWait(500);
        QVERIFY(watcher.apps().isEmpty());
        openNode();
        QTRY_COMPARE_WITH_TIMEOUT(watcher.apps(), QStringList{QStringLiteral("zoom")}, 1000);
        watcher.setEnabled(false);
        QVERIFY(watcher.apps().isEmpty());
    }

    void testBluetoothBatteryChangeUpdatesThatDeviceOnly()
    {
        BluetoothWatcher watcher;
        const QString path = QStringLiteral("/org/bluez/hci9/dev_TEST");
        watcher.m_devices = {QVariantMap{{QStringLiteral("name"), QStringLiteral("Buds")}, {QStringLiteral("battery"), 80}, {QStringLiteral("path"), path}}};
        QSignalSpy changed(&watcher, &BluetoothWatcher::devicesChanged);
        const auto report = [&](int percent) {
            watcher.onPropertiesChanged(QStringLiteral("org.bluez.Battery1"), {{QStringLiteral("Percentage"), percent}}, {},
                                        QDBusMessage::createSignal(path, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("PropertiesChanged")));
        };
        report(79);
        QCOMPARE(changed.count(), 1);
        QCOMPARE(watcher.devices().first().toMap().value(QStringLiteral("battery")).toInt(), 79);
        report(79);
        QCOMPARE(changed.count(), 1);
    }

    // The monitor's own rules must still report a program that leaves the bus.
    void testJobSenderLeavingTheBus()
    {
        JobWatcher w;
        QSignalSpy gone(&w, &JobWatcher::ownerGone);
        w.setEnabled(true);
        QVERIFY(w.enabled());
        QString name;
        {
            auto other = QDBusConnection::connectToBus(QDBusConnection::SessionBus, QStringLiteral("tst_watchers_job"));
            QVERIFY(other.isConnected());
            name = other.baseService();
        }
        QDBusConnection::disconnectFromBus(QStringLiteral("tst_watchers_job"));
        QTRY_VERIFY(std::any_of(gone.begin(), gone.end(), [&](const QList<QVariant> &args) { return args.first().toString() == name; }));
    }

    void testUpdatesParse()
    {
        QCOMPARE(UpdatesWatcher::parse(100, "Upgrades\nkernel.x86_64  6.2-1.fc45  updates\nfoo.noarch  1:1-2.fc45  updates\n"), 2);
        QCOMPARE(UpdatesWatcher::parse(0, ""), 0);
        QCOMPARE(UpdatesWatcher::parse(1, "boom"), -1);
    }

    void testUpdatesList()
    {
        const QVariantList list = UpdatesWatcher::parseList("Upgrades\nkernel-core.x86_64   6.2-1.fc45   updates\n  ark-libs.x86_64  26.12.0-1.fc45  updates \nObsoleting packages\n\n");
        QCOMPARE(list.size(), 2);
        QCOMPARE(list.at(0).toMap().value(QStringLiteral("name")).toString(), QStringLiteral("kernel-core"));
        QCOMPARE(list.at(0).toMap().value(QStringLiteral("from")).toString(), QString());
        QCOMPARE(list.at(0).toMap().value(QStringLiteral("to")).toString(), QStringLiteral("6.2-1.fc45"));
        QCOMPARE(list.at(1).toMap().value(QStringLiteral("name")).toString(), QStringLiteral("ark-libs"));
        QVERIFY(UpdatesWatcher::parseList("").isEmpty());
    }

    void testUpgradeCommand()
    {
        QCOMPARE(UpdatesWatcher::upgradeCommand(), QStringList({QStringLiteral("sudo"), QStringLiteral("dnf"), QStringLiteral("upgrade")}));
    }
};

QTEST_MAIN(TestWatchers)
#include "tst_watchers.moc"
