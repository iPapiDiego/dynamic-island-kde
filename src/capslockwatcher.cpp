#include "capslockwatcher.h"

CapsLockWatcher::CapsLockWatcher(QObject *parent)
    : QObject(parent)
{
    connect(&m_keys, &KModifierKeyInfo::keyLocked, this, &CapsLockWatcher::keyLocked);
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
    if (m_on != caps)
        Q_EMIT capsLockPressed();
    if (m_num != num)
        Q_EMIT numLockPressed();
}
