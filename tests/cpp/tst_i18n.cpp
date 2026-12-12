#include "systemstats.h"

#include <QCoreApplication>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QTest>
#include <QTranslator>

// The Spanish translation the app ships, loaded as main.cpp loads it.
class TestI18n : public QObject
{
    Q_OBJECT

    QTranslator m_translator;
    QQmlEngine m_engine;
    std::unique_ptr<QObject> m_scope;

    QString text(const char *name) const { return m_scope->property(name).toString(); }

private Q_SLOTS:
    void initTestCase()
    {
        QVERIFY2(m_translator.load(QStringLiteral(SPANISH_QM)), "no Spanish .qm");
        QCoreApplication::installTranslator(&m_translator);
        QLocale::setDefault(QLocale(QStringLiteral("es_ES")));
        QQmlComponent component(&m_engine);
        component.setData(R"(
            import QtQuick
            import "logic.js" as L
            import "weather.js" as W

            Item {
                UpdatesTab { id: updates; packages: [] }
                property string updatesTitle: find(updates, "updatesTitle").text
                function find(item, name) {
                    if (item.objectName === name)
                        return item
                    for (let i = 0; i < item.children.length; ++i) {
                        const found = find(item.children[i], name)
                        if (found)
                            return found
                    }
                    return null
                }
                readonly property var grid: L.monthGrid(2026, 11)
                property string firstCell: grid[0].d + "/" + (grid[0].m + 1)
                property string day: L.dayName(new Date(2026, 10, 12), new Date(2026, 11, 1))
                property string today: L.dayName(new Date(2026, 11, 1), new Date(2026, 11, 1))
                property string menu: L.pillMenu({ dnd: false, hidden: false })[3].label
                property string tour: L.tr(L.TOUR[0].title)
                property string weather: W.describe(0).text
                property string jobDone: L.jobDoneTitle({ title: "Copiando" })
                property string size: L.formatSize(2.7e9)
                property string meta: L.clipMeta({ kind: "text", text: "abc", time: 0 }, 120000)
                property string fresh: L.clipMeta({ kind: "link", text: "x", time: 120000 }, 120000)
                property string holiday: L.holidayLabel("spain")
            }
        )", QUrl::fromLocalFile(QStringLiteral(QML_DIR "/inline.qml")));
        m_scope.reset(component.create());
        QVERIFY2(m_scope, qPrintable(component.errorString()));
    }

    void strings()
    {
        QCOMPARE(text("updatesTitle"), QStringLiteral("Todo está al día"));
        QCOMPARE(text("today"), QStringLiteral("Hoy"));
        QCOMPARE(text("menu"), QStringLiteral("Ajustes"));
        QCOMPARE(text("tour"), QStringLiteral("Abrir el panel"));
        QCOMPARE(text("weather"), QStringLiteral("Despejado"));
        QCOMPARE(text("jobDone"), QStringLiteral("Copiado"));
        QCOMPARE(text("meta"), QStringLiteral("Texto · 3 caracteres · hace 2 min"));
        QCOMPARE(text("fresh"), QStringLiteral("Enlace · ahora mismo"));
        QCOMPARE(text("holiday"), QStringLiteral("España"));
        QCOMPARE(SystemStats::desktopName(QStringLiteral("desktop:sound")), QStringLiteral("Sonido"));
    }

    void datesAndNumbersFollowTheLocale()
    {
        QCOMPARE(text("day"), QStringLiteral("jue 12 nov"));
        // December 2026 starts on a Tuesday, and the week on Monday.
        QCOMPARE(text("firstCell"), QStringLiteral("30/11"));
        QCOMPARE(text("size"), QStringLiteral("2,7 GB"));
    }
};

QTEST_MAIN(TestI18n)
#include "tst_i18n.moc"
