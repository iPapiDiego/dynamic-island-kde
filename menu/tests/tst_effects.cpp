#include "islaeffects.h"

#include <QTest>
#include <QWindow>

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
