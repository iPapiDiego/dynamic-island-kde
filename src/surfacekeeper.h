#pragma once

#include <QObject>
#include <QTimer>

class QWindow;

// Keeps the island on a screen as screens come and go. When the compositor dismisses its layer-shell
// surface (the monitor drops as the computer sleeps, or is unplugged), LayerShellQt closes the window
// and nothing else would show it again. Everything it was set up with stays on the QWindow, so showing
// it again makes the same surface on the primary screen.
class SurfaceKeeper : public QObject
{
    Q_OBJECT

public:
    // For a window that is already shown, and is never hidden on purpose.
    explicit SurfaceKeeper(QWindow *window);

private:
    void restore();

    QWindow *m_window;
    QTimer m_settle;
};
