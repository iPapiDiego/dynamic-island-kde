/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "islaeffects.h"

#include <KWindowEffects>
#include <KWindowShadow>
#include <QEvent>
#include <QPainterPath>
#include <QTimer>
#include <QVariant>

IslaEffects::IslaEffects(QObject *parent)
    : QObject(parent)
{
}

QRegion IslaEffects::outline(const QRectF &body, qreal radius, qreal ears, bool pill)
{
    if (body.isEmpty())
        return {};
    const qreal x = body.x(), w = body.width(), h = body.height();
    const qreal r = qMax(0.0, qMin(radius, qMin(h / 2, w / 2)));
    const qreal ear = pill ? 0.0 : qMax(0.0, qMin(ears, h - r));
    const qreal top = pill ? r : 0.0;

    QPainterPath path;
    path.moveTo(x + top - ear, 0);
    path.lineTo(x + w + ear - top, 0);
    if (ear > 0)
        path.arcTo(QRectF(x + w, 0, 2 * ear, 2 * ear), 90, 90);
    else if (top > 0)
        path.arcTo(QRectF(x + w - 2 * r, 0, 2 * r, 2 * r), 90, -90);
    path.lineTo(x + w, h - r);
    path.arcTo(QRectF(x + w - 2 * r, h - 2 * r, 2 * r, 2 * r), 0, -90);
    path.lineTo(x + r, h);
    path.arcTo(QRectF(x, h - 2 * r, 2 * r, 2 * r), 270, -90);
    path.lineTo(x, ear + top);
    if (ear > 0)
        path.arcTo(QRectF(x - 2 * ear, 0, 2 * ear, 2 * ear), 0, 90);
    else if (top > 0)
        path.arcTo(QRectF(x, 0, 2 * r, 2 * r), 180, -90);
    path.closeSubpath();
    return QRegion(path.toFillPolygon().toPolygon());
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
