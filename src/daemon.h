// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusMessage>
#include <QHash>
#include <QObject>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QtQmlIntegration/qqmlintegration.h>

// The daemon of KDE Connect: which devices there are, and the settings of each one.
class Daemon : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(State state READ state NOTIFY stateChanged)
    Q_PROPERTY(QVariantList devices READ devices NOTIFY devicesChanged)
    Q_PROPERTY(QString name READ name NOTIFY settingsChanged)
    Q_PROPERTY(QVariantList providers READ providers NOTIFY settingsChanged) // [{ id, name, on }]
    Q_PROPERTY(QStringList addresses READ addresses NOTIFY settingsChanged) // of devices out of this network

public:
    enum State { Waiting, Ready, Missing };
    Q_ENUM(State)

    explicit Daemon(QObject *parent = nullptr);
    State state() const { return m_state; }
    QVariantList devices() const { return m_devices; }
    QString name() const { return m_name; }
    QVariantList providers() const { return m_providers; }
    QStringList addresses() const { return m_addresses; }

    Q_INVOKABLE void start();
    Q_INVOKABLE void search(); // tells the network again that this computer is here
    Q_INVOKABLE void rename(const QString &name);
    Q_INVOKABLE void setProvider(const QString &id, bool on);
    Q_INVOKABLE void setAddresses(const QStringList &addresses);

    // requestPairing, acceptPairing, cancelPairing or unpair
    Q_INVOKABLE void pairing(const QString &device, const QString &verb);
    Q_INVOKABLE void setPlugin(const QString &device, const QString &plugin, bool on);
    Q_INVOKABLE QVariantList plugins() const; // all that are installed: [{ id, name, about }]
    Q_INVOKABLE void readPlugins(const QString &device); // answers with pluginsRead

    // The options of a plugin, in the files where KDE Connect has them
    Q_INVOKABLE QVariant option(const QString &device, const QString &plugin, const QString &key, const QVariant &otherwise) const;
    Q_INVOKABLE void setOption(const QString &device, const QString &plugin, const QString &key, const QVariant &value);

    Q_INVOKABLE static QString localPath(const QUrl &url) { return url.toLocalFile(); }
    Q_INVOKABLE static bool isAddress(const QString &text);

Q_SIGNALS:
    void stateChanged();
    void devicesChanged();
    void settingsChanged();
    void pairingFailed(const QString &device, const QString &error);
    void pluginsRead(const QString &device, const QVariantMap &on);

private Q_SLOTS:
    void daemonSignal(const QDBusMessage &message);
    void deviceSignal(const QDBusMessage &message);

private:
    void setState(State state);
    void readAll();
    void readSettings();
    void readDevice(const QString &id);
    void publish();
    QString optionFile(const QString &device, const QString &plugin) const;

    State m_state = Waiting;
    QVariantList m_devices, m_providers;
    QHash<QString, QVariantMap> m_known;
    QStringList m_ids, m_addresses;
    QString m_name;
    QTimer m_publish;
};
