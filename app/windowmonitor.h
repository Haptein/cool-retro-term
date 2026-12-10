#ifndef WINDOWMONITOR_H
#define WINDOWMONITOR_H

#include <QObject>
#include <QPointer>
#include <QQuickWindow>

// Tracks whether a window is actually exposed (visible on screen according to
// the windowing system), which QML does not expose. On Wayland a window on
// another workspace, minimized or fully covered is reported as not exposed.
class WindowMonitor : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QQuickWindow *window READ window WRITE setWindow NOTIFY windowChanged)
    Q_PROPERTY(bool exposed READ exposed NOTIFY exposedChanged)

public:
    explicit WindowMonitor(QObject *parent = nullptr);

    QQuickWindow *window() const { return m_window; }
    void setWindow(QQuickWindow *window);

    bool exposed() const { return m_exposed; }

    // Destroys and recreates the native window, keeping its state. Needed for
    // changes that only apply at creation, such as having an alpha channel.
    Q_INVOKABLE void recreateNativeWindow();

signals:
    void windowChanged();
    void exposedChanged();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void updateExposed();

    QPointer<QQuickWindow> m_window;
    bool m_exposed = false;
};

#endif // WINDOWMONITOR_H
