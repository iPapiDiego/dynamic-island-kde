/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "islaeffects.h"

#include <KWindowEffects>
#include <KWindowShadow>
#include <LayerShellQt/Window>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QFile>
#include <QScreen>
#include <QStandardPaths>
#include <QEvent>
#include <QTimer>
#include <QVariant>

#include <cmath>

IslaEffects::IslaEffects(QObject *parent)
    : QObject(parent)
{
}

// Row by row, each ending on the pixel nearest the curve at the row's middle. (A QPainterPath turned
// into a polygon falls short of the corners by up to a pixel, which shows as an unblurred rim.)
QRegion IslaEffects::outline(const QRectF &body, qreal radius, qreal ears, bool pill)
{
    if (body.isEmpty())
        return {};
    const qreal x = body.x(), w = body.width(), h = body.height();
    const qreal r = qMax(0.0, qMin(radius, qMin(h / 2, w / 2)));
    const qreal ear = pill ? 0.0 : qMax(0.0, qMin(ears, h - r));
    // How far a quarter circle of this radius stands in from its side, this far past its centre.
    const auto inset = [](qreal radius, qreal past) { return radius - std::sqrt(qMax(0.0, radius * radius - past * past)); };

    QRegion region;
    for (int row = 0; row < qRound(h); ++row) {
        const qreal y = row + 0.5;
        qreal in = 0;
        if (y > h - r)
            in = inset(r, y - (h - r));
        else if (pill && y < r)
            in = inset(r, r - y);
        else if (y < ear)
            in = -inset(ear, ear - y); // the ear reaches out, up into the panel
        const int left = qRound(x + in), right = qRound(x + w - in);
        if (right > left)
            region += QRect(left, row, right - left, 1);
    }
    return region;
}

void IslaEffects::apply(QWindow *window, bool blur, const QRectF &body, qreal radius, qreal ears, bool pill)
{
    if (!window)
        return;
    const QRegion region = outline(body, radius, ears, pill);
    const bool on = blur && !region.isEmpty();
    if (window == m_window && on == m_blur && region == m_region)
        return;
    watch(window);
    m_blur = on;
    m_region = region;
    send();
}

void IslaEffects::noSlide(QWindow *window)
{
    if (window)
        KWindowEffects::slideWindow(window, KWindowEffects::NoEdge);
}

void IslaEffects::overlay(QWindow *window, QWindow *menu, bool front)
{
    if (!window || !menu)
        return;
    window->setFlags(window->flags() | Qt::FramelessWindowHint | Qt::WindowTransparentForInput | Qt::WindowDoesNotAcceptFocus);
    window->setScreen(menu->screen());
    window->resize(menu->size());
    auto *layer = LayerShellQt::Window::get(window);
    // A dock to KWin, as the island is: no task bar entry and none of its window animations.
    layer->setScope(QStringLiteral("dock"));
    // Under the menu while it's open; over full-screen apps too once it folds, as the island is.
    layer->setLayer(front ? LayerShellQt::Window::LayerOverlay : LayerShellQt::Window::LayerTop);
    layer->setAnchors(LayerShellQt::Window::Anchors(LayerShellQt::Window::AnchorTop | LayerShellQt::Window::AnchorLeft));
    layer->setExclusiveZone(-1);
    layer->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
    const QPoint at = menu->position() - menu->screen()->geometry().topLeft();
    layer->setMargins({at.x(), at.y(), 0, 0});
}

// KWin fades a closing Plasma popup, content and all, over the shape that is folding away. Only a KWin
// script can ask it not to, so a tiny one marks this menu's popup, found by its title.
void IslaEffects::noCloseFade(QWindow *menu)
{
    if (!menu)
        return;
    menu->setTitle(QStringLiteral("menuisla-popup"));
    static bool loaded = false;
    if (loaded)
        return;
    const QString path = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + QStringLiteral("/menuisla-kwin.js");
    QFile script(path);
    if (!script.open(QIODevice::WriteOnly | QIODevice::Truncate))
        return;
    script.write("function mark(w) {\n"
                 "    if (w && w.appletPopup && w.caption === 'menuisla-popup') w.skipsCloseAnimation = true;\n"
                 "}\n"
                 "workspace.windowAdded.connect(function (w) { mark(w); w.captionChanged.connect(function () { mark(w); }); });\n"
                 "workspace.windowList().forEach(mark);\n");
    script.close();
    loaded = true;
    const QString name = QStringLiteral("menuisla-nofade");
    auto scripting = [](const QString &method) {
        return QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/Scripting"), QStringLiteral("org.kde.kwin.Scripting"), method);
    };
    auto bus = QDBusConnection::sessionBus();
    // Sent in order, so KWin has one copy, loaded and running. start() rather than the script's number,
    // which may belong to another script.
    bus.asyncCall(scripting(QStringLiteral("unloadScript")) << name);
    bus.asyncCall(scripting(QStringLiteral("loadScript")) << path << name);
    bus.asyncCall(scripting(QStringLiteral("start")));
}

void IslaEffects::watch(QWindow *window)
{
    if (window == m_window)
        return;
    if (m_window) {
        m_window->removeEventFilter(this);
        m_window->disconnect(this);
        if (const QObject *content = m_window->property("contentItem").value<QObject *>()) {
            for (QObject *child : content->children())
                child->disconnect(this);
        }
    }
    m_window = window;
    window->installEventFilter(this);
    // Plasma's popups redo their shadow when their borders change.
    if (window->metaObject()->indexOfSignal("bordersChanged()") >= 0)
        connect(window, SIGNAL(bordersChanged()), this, SLOT(queueReassert()));
    // And whenever its theme frame's mask changes (it stays alive, hidden), the popup switches the
    // blur to what the theme says, off with some themes. Connected after Plasma's own handler, and
    // queued, so ours is the last word.
    if (const QObject *content = window->property("contentItem").value<QObject *>()) {
        for (QObject *child : content->children()) {
            if (child->metaObject()->indexOfSignal("maskChanged()") >= 0)
                connect(child, SIGNAL(maskChanged()), this, SLOT(queueReassert()));
        }
    }
    queueReassert();
}

// When the window is shown or resized, Plasma's popup sets its theme's blur, shadow and slide again,
// so ours are put back right after.
bool IslaEffects::eventFilter(QObject *watched, QEvent *event)
{
    if (watched == m_window && (event->type() == QEvent::Expose || event->type() == QEvent::Resize || event->type() == QEvent::Show))
        queueReassert();
    return false;
}

void IslaEffects::queueReassert()
{
    if (m_queued)
        return;
    m_queued = true;
    QTimer::singleShot(0, this, [this] {
        m_queued = false;
        if (!m_window || !m_window->isExposed())
            return;
        send();
        dress();
    });
}

void IslaEffects::send()
{
    ++m_sends;
    KWindowEffects::enableBlurBehind(m_window, m_blur, m_region);
    // It takes effect with the surface's next frame, which a still menu wouldn't draw by itself.
    m_window->requestUpdate();
}

void IslaEffects::dress()
{
    // A surface has one shadow: taking ours and dropping it leaves none, the theme's included.
    KWindowShadow shadow;
    shadow.setWindow(m_window);
    if (shadow.create())
        shadow.destroy();
    KWindowEffects::slideWindow(m_window, KWindowEffects::NoEdge);
}
