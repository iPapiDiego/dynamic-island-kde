#include "islaeffects.h"

#include <LayerShellQt/Window>
#include <QDBusConnection>
#include <QScreen>
#include <QTest>

#include <cmath>
#include <QWindow>

// KWin's effect loader.
class FakeKWin : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.kwin.Effects")

public:
    QStringList loaded;
    QStringList calls;

public Q_SLOTS:
    Q_SCRIPTABLE bool isEffectLoaded(const QString &name) { return loaded.contains(name); }
    Q_SCRIPTABLE bool loadEffect(const QString &name)
    {
        calls << QStringLiteral("load ") + name;
        loaded << name;
        return true;
    }
};

class TestIslaEffects : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    // The same outline as ui/IslaShape.qml draws (tst_islashape.qml checks the same points).
    void notchRegionFollowsTheShape()
    {
        const QRegion r = IslaEffects::outline(QRectF(10, 0, 180, 120), 30, 10, false);
        QVERIFY(r.contains(QPoint(100, 60)));
        QVERIFY(r.contains(QPoint(9, 0)));
        QVERIFY(r.contains(QPoint(190, 0)));
        QVERIFY(!r.contains(QPoint(2, 7)));
        QVERIFY(!r.contains(QPoint(197, 7)));
        QVERIFY(!r.contains(QPoint(5, 60)));
        QVERIFY(!r.contains(QPoint(12, 117)));
        QVERIFY(!r.contains(QPoint(187, 117)));
        QVERIFY(r.contains(QPoint(100, 118)));
    }

    void pillRegionIsRoundedAllRound()
    {
        const QRegion r = IslaEffects::outline(QRectF(10, 0, 180, 120), 30, 10, true);
        QVERIFY(r.contains(QPoint(100, 60)));
        QVERIFY(!r.contains(QPoint(12, 2)));
        QVERIFY(!r.contains(QPoint(187, 2)));
        QVERIFY(!r.contains(QPoint(12, 117)));
        QVERIFY(!r.contains(QPoint(5, 0)));
    }

    // Short of the drawn curve, unblurred pixels show inside the corner as a dark line; past it, a
    // halo. So every row ends on the pixel nearest the circle.
    void cornersStayWithinHalfAPixelOfTheCurve()
    {
        const QRegion r = IslaEffects::outline(QRectF(10, 0, 180, 120), 30, 0, true);
        for (int row = 0; row < 120; ++row) {
            const qreal y = row + 0.5;
            const qreal dy = y < 30 ? 30 - y : y > 90 ? y - 90 : 0;
            const qreal inset = 30 - std::sqrt(900 - dy * dy);
            const QRect line = (r & QRect(0, row, 300, 1)).boundingRect();
            QVERIFY2(std::abs(line.left() - (10 + inset)) <= 0.5, qPrintable(QStringLiteral("left of row %1").arg(row)));
            QVERIFY2(std::abs(line.left() + line.width() - (190 - inset)) <= 0.5, qPrintable(QStringLiteral("right of row %1").arg(row)));
        }
    }

    // The window that draws the menu closing sits where the menu was and takes nothing from the user.
    void closingOverlayTakesNoInputOrFocus()
    {
        QWindow menu;
        menu.setGeometry(120, 40, 300, 200);
        QWindow overlay;
        IslaEffects effects;
        // Ready under the open menu, where it can't be in the way of a click even if it took input...
        effects.overlay(&overlay, &menu, false);
        const auto *layer = LayerShellQt::Window::get(&overlay);
        QCOMPARE(layer->layer(), LayerShellQt::Window::LayerTop);
        const QPoint screen = menu.screen()->geometry().topLeft();
        QCOMPARE(layer->margins(), QMargins(120 - screen.x(), 40 - screen.y(), 0, 0));
        QCOMPARE(layer->anchors(), LayerShellQt::Window::Anchors(LayerShellQt::Window::AnchorTop | LayerShellQt::Window::AnchorLeft));
        QCOMPARE(layer->keyboardInteractivity(), LayerShellQt::Window::KeyboardInteractivityNone);
        QCOMPARE(layer->exclusionZone(), -1);
        QVERIFY(overlay.flags() & Qt::WindowTransparentForInput);
        QCOMPARE(overlay.size(), menu.size());
        // ...and in front of everything, full-screen apps included as the island is, once it folds.
        menu.setGeometry(130, 50, 320, 210);
        effects.overlay(&overlay, &menu, true);
        QCOMPARE(layer->layer(), LayerShellQt::Window::LayerOverlay);
        QCOMPARE(layer->margins(), QMargins(130 - screen.x(), 50 - screen.y(), 0, 0));
        QCOMPARE(overlay.size(), menu.size());
    }

    // The effect that keeps KWin's fade off the menu: loaded when it isn't (first run, KWin restarted),
    // and left alone when it is (plasmashell restarted).
    void noFadeEffectIsLoadedOnlyWhenMissing()
    {
        if (!qEnvironmentVariableIsSet("ISLAND_PRIVATE_BUS"))
            QSKIP("needs a private session bus");
        auto bus = QDBusConnection::sessionBus();
        FakeKWin kwin;
        QVERIFY(bus.registerService(QStringLiteral("org.kde.KWin")));
        QVERIFY(bus.registerObject(QStringLiteral("/Effects"), &kwin, QDBusConnection::ExportScriptableSlots));
        QWindow menu;
        IslaEffects effects;

        effects.noFade(&menu);
        QTRY_COMPARE(kwin.loaded, QStringList{QStringLiteral("menuisla-nofade-1")});
        QCOMPARE(menu.title(), QStringLiteral("menuisla-popup"));

        kwin.calls.clear();
        IslaEffects restarted;
        restarted.noFade(&menu);
        QTest::qWait(200);
        QCOMPARE(kwin.calls, QStringList{});

        kwin.loaded.clear();
        effects.noFade(&menu);
        QTRY_COMPARE(kwin.loaded.size(), 1);
        bus.unregisterObject(QStringLiteral("/Effects"));
        bus.unregisterService(QStringLiteral("org.kde.KWin"));
    }

    void nothingToBlurWhileFolded()
    {
        QVERIFY(IslaEffects::outline(QRectF(10, 0, 180, 0), 30, 10, false).isEmpty());
        QVERIFY(IslaEffects::outline(QRectF(), 30, 10, false).isEmpty());
    }

    // CLAUDE.md, performance: the region is only sent again when the shape changes.
    void sameShapeIsSentOnce()
    {
        QWindow window;
        IslaEffects effects;
        const QRectF body(8, 0, 600, 500);
        effects.apply(&window, true, body, 30, 8, false);
        QCOMPARE(effects.sends(), 1);
        effects.apply(&window, true, body, 30, 8, false);
        QCOMPARE(effects.sends(), 1);
        effects.apply(&window, true, body.adjusted(0, 0, 0, -40), 30, 8, false);
        QCOMPARE(effects.sends(), 2);
        effects.apply(&window, false, body, 30, 8, false);
        QCOMPARE(effects.sends(), 3);
        effects.apply(&window, false, body, 30, 8, false);
        QCOMPARE(effects.sends(), 3);
    }
};

QTEST_MAIN(TestIslaEffects)
#include "tst_effects.moc"
