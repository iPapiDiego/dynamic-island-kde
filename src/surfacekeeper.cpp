#include "surfacekeeper.h"

#include <QGuiApplication>
#include <QScreen>
#include <QWindow>

SurfaceKeeper::SurfaceKeeper(QWindow *window)
    : QObject(window)
    , m_window(window)
{
    // Screens settle for a moment after a resume; waiting also keeps a compositor that dismisses the
    // surface again and again from making this spin.
    m_settle.setSingleShot(true);
    m_settle.setInterval(200);
    connect(&m_settle, &QTimer::timeout, this, &SurfaceKeeper::restore);
    connect(window, &QWindow::visibleChanged, this, [this](bool visible) {
        if (!visible)
            m_settle.start();
    });
    connect(qGuiApp, &QGuiApplication::screenAdded, this, [this] { m_settle.start(); });
    connect(qGuiApp, &QGuiApplication::screenRemoved, this, [this] { m_settle.start(); });
    connect(qGuiApp, &QGuiApplication::primaryScreenChanged, this, [this] { m_settle.start(); });
}

void SurfaceKeeper::restore()
{
    QScreen *screen = QGuiApplication::primaryScreen();
    // With every monitor gone Qt keeps a stand-in with no size: wait for a real one (screenAdded).
    if (!screen || screen->geometry().isEmpty())
        return;
    if (m_window->isVisible() && m_window->screen() == screen)
        return;
    // Still up on another screen: a layer surface can't move, so it is made again.
    m_window->destroy();
    m_window->setScreen(screen);
    m_window->show();
}
