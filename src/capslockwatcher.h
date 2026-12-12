#pragma once

#include <KModifierKeyInfo>
#include <QObject>
#include <qqmlintegration.h>

// Whether Caps Lock and Num Lock are on, as the compositor announces it while enabled.
class CapsLockWatcher : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(bool on READ on NOTIFY onChanged)
    Q_PROPERTY(bool numLock READ numLock NOTIFY numLockChanged)

public:
    explicit CapsLockWatcher(QObject *parent = nullptr);

    bool enabled() const { return m_enabled; }
    void setEnabled(bool on);
    bool on() const { return m_on; }
    bool numLock() const { return m_num; }

Q_SIGNALS:
    void enabledChanged();
    void onChanged();
    void numLockChanged();
    // A key was pressed, unlike the changes above, which also follow enabled being switched
    // and the state found at startup.
    void capsLockPressed();
    void numLockPressed();

private:
    friend class TestWatchers;
    void keyLocked(Qt::Key key, bool locked);
    void show(bool caps, bool num);

    KModifierKeyInfo m_keys;
    // The keyboard's state, followed whether or not the alerts are on.
    // Until then a report is the state found at startup.
    bool m_settling = true;
    bool m_capsLocked = false;
    bool m_numLocked = false;
    bool m_enabled = false;
    bool m_on = false;
    bool m_num = false;
};
