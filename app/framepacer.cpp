#include "framepacer.h"

#include <QScreen>

#include <algorithm>
#include <cmath>
#include <cstdio>

namespace {
const qint64 NsPerMs = 1000000;
}

FramePacer::FramePacer(QObject *parent)
    : QObject(parent)
    , m_debug(qEnvironmentVariableIsSet("CRT_PACER_DEBUG"))
{
    m_clock.start();
    m_timer.setSingleShot(true);
    m_timer.setTimerType(Qt::PreciseTimer);
    connect(&m_timer, &QTimer::timeout, this, &FramePacer::timeout);
}

void FramePacer::setWindow(QQuickWindow *window)
{
    if (m_window == window)
        return;

    if (m_window)
        disconnect(m_window, nullptr, this, nullptr);

    m_window = window;

    if (m_window) {
        // frameSwapped is emitted on the render thread, when the frame has
        // been handed over to the windowing system.
        connect(m_window, &QQuickWindow::frameSwapped, this, [this]() {
            if (!m_active.load(std::memory_order_relaxed))
                return;
            m_swapNs.store(m_clock.nsecsElapsed(), std::memory_order_relaxed);
            if (!m_swapQueued.exchange(true))
                QMetaObject::invokeMethod(this, &FramePacer::frameSwapped, Qt::QueuedConnection);
        }, Qt::DirectConnection);
        connect(m_window, &QWindow::screenChanged, this, &FramePacer::followScreen);
    }

    followScreen();
    emit windowChanged();
}

void FramePacer::setRate(int rate)
{
    rate = std::max(0, rate);
    if (m_rate == rate)
        return;

    m_rate = rate;
    restart();
    emit rateChanged();
}

void FramePacer::followScreen()
{
    if (m_screen)
        disconnect(m_screen, nullptr, this, nullptr);
    m_screen = m_window ? m_window->screen() : nullptr;
    if (m_screen)
        connect(m_screen, &QScreen::refreshRateChanged, this, &FramePacer::restart);
    restart();
}

qint64 FramePacer::refreshPeriodNs() const
{
    qreal refreshRate = 60;
    if (m_window && m_window->screen() && m_window->screen()->refreshRate() >= 1)
        refreshRate = m_window->screen()->refreshRate();
    return qint64(1e9 / refreshRate);
}

void FramePacer::restart()
{
    m_timer.stop();
    m_probe = NoProbe;
    m_awaitingSwap = false;
    m_active.store(m_window && m_rate > 0, std::memory_order_relaxed);
    if (!m_window || m_rate <= 0)
        return;

    m_periodNs = refreshPeriodNs();
    m_refreshesPerTick = std::max(1, int(std::lround(1e9 / (double(m_periodNs) * m_rate))));
    // Finding the refresh cycle takes an extra frame now and then: not worth
    // it at very low rates. At high refresh rates the waits are too short to
    // tell anything.
    m_probing = m_refreshesPerTick > 1 && m_refreshesPerTick <= 6 && m_periodNs >= 8 * NsPerMs;
    m_probeDueNs = 0;
    m_located = false;
    m_searches = 0;
    m_nextTickNs = m_clock.nsecsElapsed();
    m_timer.start(0);
}

void FramePacer::timeout()
{
    doTick();
}

void FramePacer::doTick()
{
    if (!m_active.load(std::memory_order_relaxed))
        return;

    const qint64 now = m_clock.nsecsElapsed();
    const qint64 stepNs = m_periodNs * m_refreshesPerTick;
    m_lastTickNs = now;
    m_awaitingSwap = true;

    if (m_refreshesPerTick == 1) {
        // The next tick comes with the frame of this one. Should no frame
        // come (nothing to draw, or nothing drawn), carry on regardless.
        m_timer.start(int(std::max<qint64>(50, 5 * stepNs / (2 * NsPerMs))));
    } else {
        m_nextTickNs += stepNs;
        if (m_nextTickNs < now + stepNs / 4) {
            // Late: start over from here.
            m_nextTickNs = now + stepNs;
            m_probeDueNs = 0;
            m_located = false;
            m_searches = 0;
        }
        if (m_probing && m_probe == NoProbe && now >= m_probeDueNs)
            m_probe = ProbeFirstFrame;
        startTimerFor(m_nextTickNs);
    }

    emit tick();
}

void FramePacer::startTimerFor(qint64 whenNs)
{
    const qint64 now = m_clock.nsecsElapsed();
    m_timer.start(int(std::max<qint64>(0, (whenNs - now + NsPerMs / 2) / NsPerMs)));
}

void FramePacer::frameSwapped()
{
    m_swapQueued.store(false);
    if (!m_active.load(std::memory_order_relaxed) || !m_awaitingSwap)
        return;

    const qint64 swapNs = m_swapNs.load(std::memory_order_relaxed);
    if (swapNs < m_lastTickNs && m_probe != ProbeSecondFrame)
        return;     // a frame from before the tick

    if (m_refreshesPerTick == 1) {
        m_awaitingSwap = false;
        // Where frames are not held back to the refresh rate, do not run away.
        const qint64 earliest = m_lastTickNs + m_periodNs * 6 / 10;
        if (m_clock.nsecsElapsed() >= earliest)
            doTick();
        else
            startTimerFor(earliest);
        return;
    }

    switch (m_probe) {
    case NoProbe:
        m_awaitingSwap = false;
        break;
    case ProbeFirstFrame:
        // The frame of the tick has been handed over. Draw it once more: the
        // second one is only taken once the compositor has picked up the first.
        m_probeFirstSwapNs = swapNs;
        m_probe = ProbeSecondFrame;
        if (m_window)
            m_window->update();
        break;
    case ProbeSecondFrame: {
        if (swapNs <= m_probeFirstSwapNs)
            break;
        m_probe = NoProbe;
        m_awaitingSwap = false;

        // How long the frame of the tick waited to be picked up. A frame
        // handed over just after the compositor's deadline for a refresh
        // waits longest, a refresh and a few milliseconds, and the wait tells
        // how long after the deadline it came. Past some point (early or
        // late in the refresh cycle, depending on the compositor and on
        // whether it composites the window at all) every frame is picked up
        // within those few milliseconds, give or take a few, which tells
        // nothing.
        const qint64 waitNs = swapNs - m_probeFirstSwapNs;
        const qint64 now = m_clock.nsecsElapsed();
        if (waitNs > m_periodNs * 2) {
            // Something else got in between: try again at the next tick.
            m_probeDueNs = 0;
            break;
        }

        const qint64 pickUpNs = 4 * NsPerMs;
        qint64 shiftNs = 0;
        if (waitNs >= pickUpNs + m_periodNs / 3) {
            // Keep the frames a good third of a refresh after the deadline:
            // well clear of slipping into the refresh before or after, and
            // where the wait still tells when they drift.
            const qint64 afterDeadlineNs = std::max<qint64>(0, m_periodNs + pickUpNs - waitNs);
            shiftNs = m_periodNs * 37 / 100 - afterDeadlineNs;
            m_located = true;
        } else if (!m_located) {
            // No idea where in the cycle: move earlier until the deadline
            // shows. It never does where frames are not held back to the
            // refresh rate; leave the ticks alone there.
            shiftNs = -3 * NsPerMs;
            if (++m_searches > 2 * m_periodNs / (3 * NsPerMs)) {
                m_probing = false;
                shiftNs = 0;
            }
        }
        if (m_debug)
            std::fprintf(stderr, "PACER wait %.1f ms, shift %.1f ms\n", waitNs / 1e6, shiftNs / 1e6);

        m_nextTickNs += shiftNs;
        if (m_timer.isActive())
            startTimerFor(m_nextTickNs);

        // Look again soon while searching or after a large correction,
        // otherwise now and then: the refresh rate is not exactly the nominal
        // one, so the ticks drift.
        m_probeDueNs = now + (std::abs(shiftNs) > 2 * NsPerMs ? 300 : 2000) * NsPerMs;
        break;
    }
    }
}
