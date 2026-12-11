#ifndef FRAMEPACER_H
#define FRAMEPACER_H

#include <QElapsedTimer>
#include <QObject>
#include <QPointer>
#include <QQuickWindow>
#include <QScreen>
#include <QTimer>

#include <atomic>

// Tells the effects clock when to advance, so that the frames it causes are
// shown at an even pace.
//
// A plain timer of 1/rate is not in step with the display: every so often two
// of its ticks fall into the same refresh, or none does, and what moves on
// screen stutters. Instead the display is followed:
//
//  - At the rate of the display (or above), the next tick comes when the frame
//    of the previous one has been handed over, which the windowing system
//    allows once per refresh.
//  - At a lower rate, a tick comes every N refreshes. Its frame should be
//    handed over well before the compositor starts on a refresh, or a small
//    delay makes it miss that refresh. Where in the refresh cycle that is, is
//    found by now and then drawing a frame twice: the second one is only
//    taken once the compositor has picked up the first.
//
// The rate actually reached is the refresh rate divided by a whole number,
// the one nearest to the rate asked for. Nothing is drawn in between, as a
// per-frame animation would do. CRT_PACER_DEBUG prints what is measured.
class FramePacer : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QQuickWindow *window READ window WRITE setWindow NOTIFY windowChanged)
    // Ticks per second asked for; 0 stops.
    Q_PROPERTY(int rate READ rate WRITE setRate NOTIFY rateChanged)

public:
    explicit FramePacer(QObject *parent = nullptr);

    QQuickWindow *window() const { return m_window; }
    void setWindow(QQuickWindow *window);

    int rate() const { return m_rate; }
    void setRate(int rate);

signals:
    void windowChanged();
    void rateChanged();
    void tick();

private slots:
    void frameSwapped();

private:
    void followScreen();
    void restart();
    void timeout();
    void doTick();
    void startTimerFor(qint64 whenNs);
    qint64 refreshPeriodNs() const;

    QPointer<QQuickWindow> m_window;
    QPointer<QScreen> m_screen;
    int m_rate = 0;

    QElapsedTimer m_clock;
    QTimer m_timer;

    // Written on the render thread.
    std::atomic<qint64> m_swapNs { 0 };
    std::atomic<bool> m_swapQueued { false };
    std::atomic<bool> m_active { false };

    int m_refreshesPerTick = 1;
    qint64 m_periodNs = 0;          // of one refresh
    qint64 m_lastTickNs = 0;
    qint64 m_nextTickNs = 0;
    bool m_awaitingSwap = false;    // the frame of the last tick has not been handed over yet

    enum Probe { NoProbe, ProbeFirstFrame, ProbeSecondFrame };
    Probe m_probe = NoProbe;
    qint64 m_probeDueNs = 0;
    qint64 m_probeFirstSwapNs = 0;
    bool m_probing = false;
    bool m_located = false;         // the ticks have been placed in the refresh cycle
    int m_searches = 0;
    const bool m_debug;
};

#endif // FRAMEPACER_H
