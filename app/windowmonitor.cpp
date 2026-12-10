#include "windowmonitor.h"

#include <QEvent>

WindowMonitor::WindowMonitor(QObject *parent)
    : QObject(parent)
{
}

void WindowMonitor::setWindow(QQuickWindow *window)
{
    if (m_window == window)
        return;

    if (m_window)
        m_window->removeEventFilter(this);

    m_window = window;

    if (m_window)
        m_window->installEventFilter(this);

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
