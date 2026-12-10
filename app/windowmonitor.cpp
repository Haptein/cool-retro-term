#include "windowmonitor.h"

#include <QCoreApplication>
#include <QEvent>
#include <QKeyEvent>
#include <QImage>

#include <cstdio>

WindowMonitor::WindowMonitor(QObject *parent)
    : QObject(parent)
    , m_bench(qEnvironmentVariableIsSet("CRT_BENCH"))
{
    if (m_bench) {
        m_benchClock.start();
        m_benchTimer.setInterval(1000);
        m_benchTimer.setTimerType(Qt::PreciseTimer);
        connect(&m_benchTimer, &QTimer::timeout, this, &WindowMonitor::printBenchLine);
    }
}

void WindowMonitor::setWindow(QQuickWindow *window)
{
    if (m_window == window)
        return;

    if (m_window) {
        m_window->removeEventFilter(this);
        disconnect(m_window, nullptr, this, nullptr);
    }

    m_window = window;

    if (m_window) {
        m_window->installEventFilter(this);
        if (m_bench) {
            // frameSwapped is emitted on the render thread.
            connect(m_window, &QQuickWindow::frameSwapped, this,
                    [this]() { m_frames.fetch_add(1, std::memory_order_relaxed); },
                    Qt::DirectConnection);
            m_benchTimer.start();
        }
        if (qEnvironmentVariableIsSet("CRT_BENCH_GRAB"))
            QTimer::singleShot(4000, this, &WindowMonitor::grabWindow);
        const int keysPerSecond = qEnvironmentVariableIntValue("CRT_BENCH_KEYS");
        if (keysPerSecond > 0) {
            m_keyTimer.setInterval(1000 / keysPerSecond);
            m_keyTimer.setTimerType(Qt::PreciseTimer);
            connect(&m_keyTimer, &QTimer::timeout, this, &WindowMonitor::typeKey, Qt::UniqueConnection);
            m_keyTimer.start();
        }
    } else {
        m_benchTimer.stop();
        m_keyTimer.stop();
    }

    updateExposed();
    emit windowChanged();
}

void WindowMonitor::recreateNativeWindow()
{
    if (!m_window || !m_window->handle())
        return;
    const QWindow::Visibility visibility = m_window->visibility();
    m_window->destroy();
    m_window->setVisibility(visibility);
}

bool WindowMonitor::eventFilter(QObject *watched, QEvent *event)
{
    if (watched == m_window && event->type() == QEvent::Expose)
        updateExposed();
    return QObject::eventFilter(watched, event);
}

void WindowMonitor::updateExposed()
{
    const bool exposed = m_window && m_window->isExposed();
    if (exposed == m_exposed)
        return;
    m_exposed = exposed;
    emit exposedChanged();
}

void WindowMonitor::grabWindow()
{
    if (!m_window)
        return;
    const QString path = qEnvironmentVariable("CRT_BENCH_GRAB");
    if (!m_window->grabWindow().save(path))
        std::fprintf(stderr, "CRTBENCH could not save %s\n", qPrintable(path));
}

// Sends real key events through the window, so that they take the same path
// as typing: 60 characters, then Return.
void WindowMonitor::typeKey()
{
    if (!m_window)
        return;
    const bool newLine = (++m_keysTyped % 61) == 0;
    const int key = newLine ? Qt::Key_Return : Qt::Key_X;
    const QString text = newLine ? QStringLiteral("\r") : QStringLiteral("x");
    QCoreApplication::postEvent(m_window, new QKeyEvent(QEvent::KeyPress, key, Qt::NoModifier, text));
    QCoreApplication::postEvent(m_window, new QKeyEvent(QEvent::KeyRelease, key, Qt::NoModifier, text));
}

void WindowMonitor::printBenchLine()
{
    if (!m_window)
        return;
    std::fprintf(stderr, "CRTBENCH ms=%lld frames=%llu exposed=%d active=%d width=%d height=%d\n",
                 static_cast<long long>(m_benchClock.elapsed()),
                 static_cast<unsigned long long>(m_frames.load(std::memory_order_relaxed)),
                 m_window->isExposed() ? 1 : 0,
                 m_window->isActive() ? 1 : 0,
                 int(m_window->width() * m_window->devicePixelRatio()),
                 int(m_window->height() * m_window->devicePixelRatio()));
    std::fflush(stderr);
}
