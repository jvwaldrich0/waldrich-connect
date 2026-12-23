// SPDX-License-Identifier: GPL-3.0-or-later
#include "remote.h"
#include "service.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QPoint>
#include <QQmlEngine>

using namespace Qt::StringLiterals;

Remote::Remote(QObject *parent)
    : QObject(parent)
{
    m_later.setSingleShot(true);
    m_later.setInterval(0);
    connect(&m_later, &QTimer::timeout, this, &Remote::refresh);
    connect(this, &Remote::changed, this, &Remote::attach);
}

void Remote::componentComplete()
{
    m_complete = true;
    attach();
}

void Remote::attach()
{
    if (!m_complete)
        return;
    const QString path = m_on ? m_path : QString(), iface = m_on ? m_iface : QString();
    if (path == m_boundPath && iface == m_boundIface)
        return;
    auto bus = QDBusConnection::sessionBus();
    if (!m_boundPath.isEmpty())
        bus.disconnect(SERVICE, m_boundPath, m_boundIface, QString(), this, SLOT(received(QDBusMessage)));
    m_boundPath = path;
    m_boundIface = iface;
    ++m_round;
    if (!m_values.isEmpty()) {
        m_values.clear();
        Q_EMIT valuesChanged();
    }
    if (path.isEmpty() || iface.isEmpty())
        return;
    bus.connect(SERVICE, path, iface, QString(), this, SLOT(received(QDBusMessage)));
    refresh();
}

void Remote::received(const QDBusMessage &message)
{
    QVariantList arguments;
    for (const QVariant &argument : message.arguments())
        arguments.append(plain(argument));
    Q_EMIT emitted(message.member(), arguments);
    m_later.start();
}

void Remote::refresh()
{
    if (m_boundPath.isEmpty())
        return;
    auto ask = QDBusMessage::createMethodCall(SERVICE, m_boundPath, u"org.freedesktop.DBus.Properties"_s, u"GetAll"_s);
    ask << m_boundIface;
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(ask), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, round = m_round](QDBusPendingCallWatcher *watcher) {
        watcher->deleteLater();
        const QDBusPendingReply<QVariantMap> reply = *watcher;
        if (round != m_round || reply.isError())
            return;
        QVariantMap values;
        const QVariantMap raw = reply.value();
        for (auto it = raw.begin(); it != raw.end(); ++it)
            values.insert(it.key(), plain(it.value()));
        if (values == m_values)
            return;
        m_values = values;
        Q_EMIT valuesChanged();
    });
}

void Remote::call(const QString &method, const QString &signature, const QVariantList &arguments, const QJSValue &done)
{
    if (m_boundPath.isEmpty())
        return;
    auto message = QDBusMessage::createMethodCall(SERVICE, m_boundPath, m_boundIface, method);
    message.setArguments(typed(signature, arguments));
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, method, done](QDBusPendingCallWatcher *watcher) {
        watcher->deleteLater();
        const QDBusMessage reply = watcher->reply();
        if (reply.type() == QDBusMessage::ErrorMessage) {
            Q_EMIT failed(method, reply.errorMessage());
            return;
        }
        auto *engine = qmlEngine(this);
        if (!done.isCallable() || !engine)
            return;
        const QVariantList results = reply.arguments();
        const QJSValue result = done.call({engine->toScriptValue(results.isEmpty() ? QVariant() : plain(results.first()))});
        if (result.isError())
            qWarning("%s: %s", qPrintable(method), qPrintable(result.toString()));
    });
}

void Remote::set(const QString &property, const QVariant &value)
{
    if (m_boundPath.isEmpty() || !m_values.contains(property))
        return;
    QVariant typed = value;
    typed.convert(m_values.value(property).metaType());
    auto message = QDBusMessage::createMethodCall(SERVICE, m_boundPath, u"org.freedesktop.DBus.Properties"_s, u"Set"_s);
    message << m_boundIface << property << QVariant::fromValue(QDBusVariant(typed));
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, property](QDBusPendingCallWatcher *watcher) {
        watcher->deleteLater();
        if (watcher->isError())
            Q_EMIT failed(property, watcher->error().message());
        m_later.start();
    });
}

QVariantList Remote::typed(const QString &signature, const QVariantList &arguments)
{
    QVariantList result;
    qsizetype at = 0;
    for (QVariant value : arguments) {
        if (value.metaType() == QMetaType::fromType<QJSValue>())
            value = value.value<QJSValue>().toVariant();
        const QStringView rest = QStringView(signature).sliced(qMin(at, signature.size()));
        const auto take = [&](QStringView kind) {
            if (!rest.startsWith(kind))
                return false;
            at += kind.size();
            return true;
        };
        if (take(u"a{sv}"))
            result.append(QVariant(value.toMap()));
        else if (take(u"(ii)"))
            result.append(QVariant(value.toPointF().toPoint()));
        else if (take(u"as"))
            result.append(QVariant(value.toStringList()));
        else if (take(u"av"))
            result.append(QVariant(value.toList()));
        else if (take(u"i"))
            result.append(value.toInt());
        else if (take(u"x"))
            result.append(value.toLongLong());
        else if (take(u"b"))
            result.append(value.toBool());
        else if (take(u"s"))
            result.append(value.toString());
        else
            result.append(value);
    }
    return result;
}

QVariant Remote::plain(const QVariant &value)
{
    if (value.metaType() == QMetaType::fromType<QDBusVariant>())
        return plain(value.value<QDBusVariant>().variant());
    if (value.metaType() == QMetaType::fromType<QByteArray>())
        return QString::fromUtf8(value.toByteArray());
    if (value.metaType() != QMetaType::fromType<QDBusArgument>())
        return value;
    const auto argument = value.value<QDBusArgument>();
    if (argument.currentSignature() == "a{sv}"_L1) {
        QVariantMap map = qdbus_cast<QVariantMap>(argument);
        for (QVariant &item : map)
            item = plain(item);
        return map;
    }
    return {};
}
