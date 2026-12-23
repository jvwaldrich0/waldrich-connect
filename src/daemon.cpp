// SPDX-License-Identifier: GPL-3.0-or-later
#include "daemon.h"
#include "service.h"

#include <KPluginMetaData>
#include <QCollator>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QDBusVariant>
#include <QDir>
#include <QHostAddress>
#include <QSettings>
#include <QStandardPaths>

using namespace Qt::StringLiterals;

static const QString DAEMON = u"org.kde.kdeconnect.daemon"_s;
static const QString DEVICE = u"org.kde.kdeconnect.device"_s;

static QDBusMessage message(const QString &path, const QString &iface, const QString &method, const QVariantList &arguments = {})
{
    auto message = QDBusMessage::createMethodCall(SERVICE, path, iface, method);
    message.setArguments(arguments);
    return message;
}

template<typename Reply, typename Done>
static void ask(QObject *context, const QDBusMessage &message, Done done)
{
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), context);
    QObject::connect(watcher, &QDBusPendingCallWatcher::finished, context, [done](QDBusPendingCallWatcher *watcher) {
        watcher->deleteLater();
        const QDBusPendingReply<Reply> reply = *watcher;
        done(reply);
    });
}

template<typename Done>
static void after(QObject *context, const QDBusMessage &message, Done done) // when the answer itself says nothing
{
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), context);
    QObject::connect(watcher, &QDBusPendingCallWatcher::finished, context, [done](QDBusPendingCallWatcher *watcher) {
        watcher->deleteLater();
        done();
    });
}

static void tell(const QDBusMessage &message)
{
    QDBusConnection::sessionBus().asyncCall(message);
}

Daemon::Daemon(QObject *parent)
    : QObject(parent)
{
    auto bus = QDBusConnection::sessionBus();
    m_publish.setSingleShot(true);
    m_publish.setInterval(0);
    connect(&m_publish, &QTimer::timeout, this, &Daemon::publish);

    auto *watcher = new QDBusServiceWatcher(SERVICE, bus, QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(watcher, &QDBusServiceWatcher::serviceRegistered, this, [this] { QTimer::singleShot(200, this, &Daemon::readAll); });
    connect(watcher, &QDBusServiceWatcher::serviceUnregistered, this, [this] {
        m_known.clear();
        m_ids.clear();
        publish();
        setState(Missing);
    });
    bus.connect(SERVICE, ROOT, DAEMON, QString(), this, SLOT(daemonSignal(QDBusMessage)));
    // every device is under the same interface: one rule for all of them, also for those to come
    bus.connect(SERVICE, QString(), DEVICE, QString(), this, SLOT(deviceSignal(QDBusMessage)));
}

void Daemon::setState(State state)
{
    if (state == m_state)
        return;
    m_state = state;
    Q_EMIT stateChanged();
}

void Daemon::start()
{
    setState(Waiting);
    // Asking for its name is enough for the bus to start it
    auto start = QDBusMessage::createMethodCall(u"org.freedesktop.DBus"_s, u"/org/freedesktop/DBus"_s, u"org.freedesktop.DBus"_s, u"StartServiceByName"_s);
    start << SERVICE << 0u;
    ask<uint>(this, start, [this](const QDBusPendingReply<uint> &reply) {
        if (reply.isError() && !QDBusConnection::sessionBus().interface()->isServiceRegistered(SERVICE))
            setState(Missing);
        else
            readAll();
    });
}

void Daemon::readAll()
{
    readSettings();
    ask<QStringList>(this, message(ROOT, DAEMON, u"devices"_s), [this](const QDBusPendingReply<QStringList> &reply) {
        if (reply.isError()) {
            setState(Missing);
            return;
        }
        m_ids = reply.value();
        m_known.removeIf([this](const auto &it) { return !m_ids.contains(it.key()); });
        for (const QString &id : std::as_const(m_ids))
            readDevice(id);
        m_publish.start();
    });
}

void Daemon::readSettings()
{
    ask<QString>(this, message(ROOT, DAEMON, u"announcedName"_s), [this](const QDBusPendingReply<QString> &reply) {
        if (!reply.isError() && m_name != reply.value()) {
            m_name = reply.value();
            Q_EMIT settingsChanged();
        }
    });
    ask<QStringList>(this, message(ROOT, DAEMON, u"linkProviders"_s), [this](const QDBusPendingReply<QStringList> &reply) {
        QVariantList providers;
        for (const QString &line : reply.isError() ? QStringList() : reply.value()) { // Name|id|enabled
            const QStringList parts = line.split(u'|');
            if (parts.size() == 3)
                providers.append(QVariantMap{{u"id"_s, parts[1]}, {u"name"_s, parts[0]}, {u"on"_s, parts[2] == "enabled"_L1}});
        }
        if (providers != m_providers) {
            m_providers = providers;
            Q_EMIT settingsChanged();
        }
    });
    auto get = message(ROOT, u"org.freedesktop.DBus.Properties"_s, u"Get"_s, {DAEMON, u"customDevices"_s});
    ask<QDBusVariant>(this, get, [this](const QDBusPendingReply<QDBusVariant> &reply) {
        const QStringList addresses = reply.isError() ? QStringList() : reply.value().variant().toStringList();
        if (addresses != m_addresses) {
            m_addresses = addresses;
            Q_EMIT settingsChanged();
        }
    });
}

void Daemon::readDevice(const QString &id)
{
    ask<QVariantMap>(this, message(DEVICES + id, u"org.freedesktop.DBus.Properties"_s, u"GetAll"_s, {DEVICE}), [this, id](const QDBusPendingReply<QVariantMap> &reply) {
        if (reply.isError() && m_ids.removeOne(id)) { // gone in the meantime
            m_known.remove(id);
            m_publish.start();
        }
        if (reply.isError() || !m_ids.contains(id))
            return;
        const QVariantMap raw = reply.value();
        const auto get = [&](const char *name) { return raw.value(QLatin1String(name)); };
        const bool paired = get("isPaired").toBool(), reachable = get("isReachable").toBool();
        QVariantMap device{
            {u"id"_s, id},
            {u"path"_s, DEVICES + id},
            {u"name"_s, get("name")},
            {u"type"_s, get("type")},
            {u"reachable"_s, reachable},
            {u"paired"_s, paired},
            {u"asking"_s, get("isPairRequested").toBool()}, // this computer asked
            {u"asked"_s, get("isPairRequestedByPeer").toBool()}, // the device did
            {u"key"_s, get("verificationKey")},
            {u"addresses"_s, get("reachableAddresses").toStringList()},
            {u"links"_s, get("activeProviderNames").toStringList()},
            {u"supported"_s, get("supportedPlugins").toStringList()},
        };
        ask<QStringList>(this, message(DEVICES + id, DEVICE, u"loadedPlugins"_s), [this, id, device](const QDBusPendingReply<QStringList> &reply) {
            if (!m_ids.contains(id))
                return;
            QVariantMap known = device;
            QVariantMap loaded;
            if (!reply.isError() && device.value(u"reachable"_s).toBool() && device.value(u"paired"_s).toBool())
                for (const QString &plugin : reply.value())
                    loaded.insert(plugin.mid(11), true); // without kdeconnect_
            known.insert(u"has"_s, loaded);
            if (m_known.value(id) == known)
                return;
            m_known.insert(id, known);
            m_publish.start();
        });
    });
}

void Daemon::publish()
{
    if (std::any_of(m_ids.cbegin(), m_ids.cend(), [this](const QString &id) { return !m_known.contains(id); }))
        return; // all of them at once, so that the window opens the right one
    QVariantList devices;
    for (const QString &id : std::as_const(m_ids))
        devices.append(m_known.value(id));
    const auto rank = [](const QVariantMap &d) {
        const bool reachable = d.value(u"reachable"_s).toBool(), paired = d.value(u"paired"_s).toBool();
        return reachable && paired ? 0 : reachable ? 1 : 2;
    };
    QCollator collator;
    collator.setNumericMode(true);
    std::sort(devices.begin(), devices.end(), [&](const QVariant &a, const QVariant &b) {
        const QVariantMap x = a.toMap(), y = b.toMap();
        if (rank(x) != rank(y))
            return rank(x) < rank(y);
        const int order = collator.compare(x.value(u"name"_s).toString(), y.value(u"name"_s).toString());
        return order ? order < 0 : x.value(u"id"_s).toString() < y.value(u"id"_s).toString();
    });
    if (devices != m_devices) {
        m_devices = devices;
        Q_EMIT devicesChanged();
    }
    if (QDBusConnection::sessionBus().interface()->isServiceRegistered(SERVICE))
        setState(Ready);
}

void Daemon::daemonSignal(const QDBusMessage &message)
{
    const QString name = message.member();
    if (name == "deviceAdded"_L1 || name == "deviceRemoved"_L1 || name == "deviceListChanged"_L1)
        readAll();
    else if (name == "deviceVisibilityChanged"_L1 && !message.arguments().isEmpty())
        readDevice(message.arguments().first().toString());
    else if (name == "announcedNameChanged"_L1 || name == "linkProvidersChanged"_L1 || name == "customDevicesChanged"_L1)
        readSettings();
}

void Daemon::deviceSignal(const QDBusMessage &message)
{
    const QString id = message.path().section(u'/', -1);
    if (!m_ids.contains(id))
        return;
    if (message.member() == "pairingFailed"_L1)
        Q_EMIT pairingFailed(id, message.arguments().value(0).toString());
    readDevice(id);
}

void Daemon::search()
{
    tell(message(ROOT, DAEMON, u"forceOnNetworkChange"_s));
}

void Daemon::rename(const QString &name)
{
    if (!name.trimmed().isEmpty() && name.trimmed() != m_name)
        tell(message(ROOT, DAEMON, u"setAnnouncedName"_s, {name.trimmed()}));
}

void Daemon::setProvider(const QString &id, bool on)
{
    after(this, message(ROOT, DAEMON, u"setLinkProviderState"_s, {id, on}), [this] { readSettings(); });
}

void Daemon::setAddresses(const QStringList &addresses)
{
    const QVariant value = QVariant::fromValue(QDBusVariant(addresses));
    after(this, message(ROOT, u"org.freedesktop.DBus.Properties"_s, u"Set"_s, {DAEMON, u"customDevices"_s, value}), [this] {
        readSettings();
        search();
    });
}

void Daemon::pairing(const QString &device, const QString &verb)
{
    after(this, message(DEVICES + device, DEVICE, verb), [this, device] { readDevice(device); });
}

void Daemon::setPlugin(const QString &device, const QString &plugin, bool on)
{
    after(this, message(DEVICES + device, DEVICE, u"setPluginEnabled"_s, {plugin, on}), [this, device] {
        readDevice(device);
        readPlugins(device);
    });
}

QVariantList Daemon::plugins() const
{
    QList<KPluginMetaData> found = KPluginMetaData::findPlugins(u"kdeconnect"_s);
    QCollator collator;
    std::sort(found.begin(), found.end(), [&](const auto &a, const auto &b) { return collator.compare(a.name(), b.name()) < 0; });
    QVariantList list;
    for (const KPluginMetaData &plugin : std::as_const(found))
        if (!plugin.name().isEmpty() && plugin.name() != plugin.pluginId()) // those without a name aren't meant to be seen
            list.append(QVariantMap{{u"id"_s, plugin.pluginId()}, {u"name"_s, plugin.name()}, {u"about"_s, plugin.description()}});
    return list;
}

void Daemon::readPlugins(const QString &device)
{
    auto on = std::make_shared<QVariantMap>();
    const QVariantList all = plugins();
    auto left = std::make_shared<qsizetype>(all.size());
    for (const QVariant &plugin : all) {
        const QString id = plugin.toMap().value(u"id"_s).toString();
        ask<bool>(this, message(DEVICES + device, DEVICE, u"isPluginEnabled"_s, {id}), [this, on, left, id, device](const QDBusPendingReply<bool> &reply) {
            on->insert(id, !reply.isError() && reply.value());
            if (--*left == 0)
                Q_EMIT pluginsRead(device, *on);
        });
    }
}

QString Daemon::optionFile(const QString &device, const QString &plugin) const
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/kdeconnect/"_L1 + device + u'/' + plugin + "/config"_L1;
}

QVariant Daemon::option(const QString &device, const QString &plugin, const QString &key, const QVariant &otherwise) const
{
    const QSettings settings(optionFile(device, plugin), QSettings::IniFormat);
    QVariant value = settings.value(key, otherwise);
    if (value.metaType() == QMetaType::fromType<QByteArray>())
        value = QString::fromUtf8(value.toByteArray());
    if (otherwise.isValid())
        value.convert(otherwise.metaType()); // a file only has text
    return value;
}

void Daemon::setOption(const QString &device, const QString &plugin, const QString &key, const QVariant &value)
{
    const QString file = optionFile(device, plugin);
    QDir().mkpath(file.section(u'/', 0, -2));
    {
        QSettings settings(file, QSettings::IniFormat);
        settings.setValue(key, value);
    }
    QDBusConnection::sessionBus().send(QDBusMessage::createSignal(u"/kdeconnect/"_s + device + u'/' + plugin, u"org.kde.kdeconnect.config"_s, u"configChanged"_s));
}

bool Daemon::isAddress(const QString &text)
{
    return !QHostAddress(text.trimmed()).isNull();
}
