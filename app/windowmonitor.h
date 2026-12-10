#ifndef WINDOWMONITOR_H
#define WINDOWMONITOR_H

#include <QElapsedTimer>
#include <QObject>
#include <QPointer>
#include <QQuickWindow>
#include <QTimer>

#include <atomic>

// Tracks whether a window is actually exposed (visible on screen according to
// the windowing system), which QML does not expose. On Wayland a window on
// another workspace, minimized or fully covered is reported as not exposed.
//
// With CRT_BENCH set it also prints the number of presented frames once per
// second to stderr, for scripts/bench.py. CRT_BENCH_GRAB=<file.png> saves a
// screenshot of the window a few seconds after it is shown (or at the times
// given by CRT_BENCH_GRAB_MS), and
// CRT_BENCH_KEYS=<n> types n characters per second into the window.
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
    void printBenchLine();
    void grabWindow(int index);
    void typeKey();

    QPointer<QQuickWindow> m_window;
    bool m_exposed = false;

    bool m_bench = false;
    std::atomic<quint64> m_frames { 0 };
    QTimer m_benchTimer;
    QElapsedTimer m_benchClock;
    QTimer m_keyTimer;
    int m_keysTyped = 0;
};

#endif // WINDOWMONITOR_H
