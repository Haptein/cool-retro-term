#include "powermonitor.h"

#ifdef QT_DBUS_LIB
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>

namespace {
const QString upowerService = QStringLiteral("org.freedesktop.UPower");
const QString upowerPath = QStringLiteral("/org/freedesktop/UPower");
const QString propertiesInterface = QStringLiteral("org.freedesktop.DBus.Properties");
const QString onBatteryProperty = QStringLiteral("OnBattery");
}
#endif

PowerMonitor::PowerMonitor(QObject *parent)
    : QObject(parent)
{
    // CRT_BENCH_BATTERY=0|1 forces the state, to test without unplugging.
    if (qEnvironmentVariableIsSet("CRT_BENCH_BATTERY")) {
        m_onBattery = qEnvironmentVariableIntValue("CRT_BENCH_BATTERY") != 0;
        return;
    }

#ifdef QT_DBUS_LIB
    QDBusConnection bus = QDBusConnection::systemBus();
    if (!bus.isConnected())
        return;

    // Changes are pushed by UPower, there is no polling.
    bus.connect(upowerService, upowerPath, propertiesInterface, QStringLiteral("PropertiesChanged"),
                this, SLOT(propertiesChanged(QString, QVariantMap, QStringList)));

    QDBusMessage get = QDBusMessage::createMethodCall(upowerService, upowerPath, propertiesInterface,
                                                      QStringLiteral("Get"));
    get << upowerService << onBatteryProperty;
    auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(get), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *call) {
        const QDBusPendingReply<QDBusVariant> reply = *call;
        if (!reply.isError())
            setOnBattery(reply.value().variant().toBool());
        call->deleteLater();
    });
#endif
}

void PowerMonitor::propertiesChanged(const QString &interface, const QVariantMap &changed,
                                     const QStringList &invalidated)
{
    Q_UNUSED(invalidated)
#ifdef QT_DBUS_LIB
    if (interface != upowerService)
        return;
    const auto it = changed.constFind(onBatteryProperty);
    if (it != changed.constEnd())
        setOnBattery(it.value().toBool());
#else
    Q_UNUSED(interface)
    Q_UNUSED(changed)
#endif
}

void PowerMonitor::setOnBattery(bool onBattery)
{
    if (m_onBattery == onBattery)
        return;
    m_onBattery = onBattery;
    emit onBatteryChanged();
}
