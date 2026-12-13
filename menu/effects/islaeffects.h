/*
    SPDX-FileCopyrightText: 2026 iPapiDiego

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <QPointer>
#include <QRectF>
#include <QRegion>
#include <QWindow>

// What Menú Isla's popup needs from the window system and QML can't ask for: blur behind the menu's
// own outline, without the theme's shadow (which follows the theme's frame) or Plasma's slide-in
// (the menu grows by itself). Only this popup is touched.
class IslaEffects : public QObject
{
    Q_OBJECT
    // Times a region has been handed to KWin, for measuring.
    Q_PROPERTY(int sends READ sends)

public:
    explicit IslaEffects(QObject *parent = nullptr);

    // The outline of ui/IslaShape.qml: body is its bodyX, bodyWidth and bodyHeight.
    static QRegion outline(const QRectF &body, qreal radius, qreal ears, bool pill);

    Q_INVOKABLE void apply(QWindow *window, bool blur, const QRectF &body, qreal radius, qreal ears, bool pill);
    // Before the popup shows: Plasma asks KWin to slide it in each time.
    Q_INVOKABLE void noSlide(QWindow *window);
    // Sets a window up over where the menu is, as a layer-shell surface that takes no keyboard or
    // clicks and shows in no task bar. front: above everything, full-screen apps included.
    Q_INVOKABLE void overlay(QWindow *window, QWindow *menu, bool front);
    // Asks KWin not to fade the menu's popup out when it closes.
    Q_INVOKABLE void noCloseFade(QWindow *menu);
    int sends() const { return m_sends; }

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private Q_SLOTS:
    void queueReassert();

private:
    void watch(QWindow *window);
    void send();
    void dress();

    QPointer<QWindow> m_window;
    QRegion m_region;
    bool m_blur = false;
    bool m_queued = false;
    int m_sends = 0;
};
