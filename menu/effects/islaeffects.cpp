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
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QScreen>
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

// KWin fades Plasma's popups in and out, over the menu's own growing and folding. Only a KWin effect
// can claim the popup from those fades; this menu's (menu/kwin-effect/) is loaded on the spot, without
// touching the user's effect settings.
void IslaEffects::noFade(QWindow *menu)
{
    if (!menu)
        return;
    // How the effect finds it.
    menu->setTitle(QStringLiteral("menuisla-popup"));
    // The number is the effect's version: raise it, and the installed folder's, when the effect changes.
    const QString name = QStringLiteral("menuisla-nofade-1");
    auto effects = [](const QString &method) {
        return QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/Effects"), QStringLiteral("org.kde.kwin.Effects"), method);
    };
    // Asked each time the menu opens, as KWin may have restarted.
    auto *check = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(effects(QStringLiteral("isEffectLoaded")) << name), this);
    connect(check, &QDBusPendingCallWatcher::finished, this, [check, name, effects] {
        check->deleteLater();
        const QDBusPendingReply<bool> there = *check;
        if (there.isError() || there.value())
            return;
        auto bus = QDBusConnection::sessionBus();
        bus.asyncCall(effects(QStringLiteral("loadEffect")) << name);
        // The KWin scripts that did half of this before, if this KWin still has them.
        for (const char *old : {"menuisla-nofade", "menuisla-nofade-1"}) {
            auto unload = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/Scripting"),
                                                         QStringLiteral("org.kde.kwin.Scripting"), QStringLiteral("unloadScript"));
            bus.asyncCall(unload << QString::fromLatin1(old));
        }
    });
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
}
