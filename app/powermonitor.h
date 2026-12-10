#ifndef POWERMONITOR_H
#define POWERMONITOR_H

#include <QObject>
#include <QStringList>
#include <QVariantMap>

// Reports whether the computer runs on battery, using UPower where available.
// Without UPower (or on other platforms) it always reports mains power.
class PowerMonitor : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool onBattery READ onBattery NOTIFY onBatteryChanged)

public:
    explicit PowerMonitor(QObject *parent = nullptr);

    bool onBattery() const { return m_onBattery; }

signals:
    void onBatteryChanged();

private slots:
    void propertiesChanged(const QString &interface, const QVariantMap &changed,
                           const QStringList &invalidated);

private:
    void setOnBattery(bool onBattery);

    bool m_onBattery = false;
};

#endif // POWERMONITOR_H
