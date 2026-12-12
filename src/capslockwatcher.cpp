#include "capslockwatcher.h"

#include <QTimer>

namespace
{
// Long enough for the compositor to report what is already locked.
constexpr int kSettleMs = 500;
}

CapsLockWatcher::CapsLockWatcher(QObject *parent)
    : QObject(parent)
{
    connect(&m_keys, &KModifierKeyInfo::keyLocked, this, &CapsLockWatcher::keyLocked);
    // Known already if the backend answered at once; otherwise it reports it from the event loop, so
    // the wait is counted from when that runs.
    m_capsLocked = m_keys.isKeyLocked(Qt::Key_CapsLock);
    m_numLocked = m_keys.isKeyLocked(Qt::Key_NumLock);
    QTimer::singleShot(0, this, [this] { QTimer::singleShot(kSettleMs, this, [this] { m_settling = false; }); });
}

void CapsLockWatcher::setEnabled(bool on)
{
    if (on == m_enabled)
        return;
    m_enabled = on;
    // What's already on isn't news: only keys pressed from now on get an alert.
    show(on && m_capsLocked, on && m_numLocked);
    Q_EMIT enabledChanged();
}

void CapsLockWatcher::show(bool caps, bool num)
{
    if (caps != m_on) {
        m_on = caps;
        Q_EMIT onChanged();
    }
    if (num != m_num) {
        m_num = num;
        Q_EMIT numLockChanged();
    }
}

void CapsLockWatcher::keyLocked(Qt::Key key, bool locked)
{
    if (key == Qt::Key_CapsLock)
        m_capsLocked = locked;
    else if (key == Qt::Key_NumLock)
        m_numLocked = locked;
    else
        return;
    if (!m_enabled)
        return;
    const bool caps = m_on, num = m_num;
    show(m_capsLocked, m_numLocked);
    if (m_settling)
        return;
    if (m_on != caps)
        Q_EMIT capsLockPressed();
    if (m_num != num)
        Q_EMIT numLockPressed();
}
