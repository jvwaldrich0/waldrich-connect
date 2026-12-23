// SPDX-License-Identifier: GPL-3.0-or-later
#include "messages.h"
#include "service.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QDir>
#include <QStandardPaths>

using namespace Qt::StringLiterals;

struct Number { // the struct that the daemon expects for each number
    QString text;
};
Q_DECLARE_METATYPE(Number)
static QDBusArgument &operator<<(QDBusArgument &argument, const Number &number)
{
    argument.beginStructure();
    argument << number.text;
    argument.endStructure();
    return argument;
}
static const QDBusArgument &operator>>(const QDBusArgument &argument, Number &number)
{
    argument.beginStructure();
    argument >> number.text;
    argument.endStructure();
    return argument;
}

static const QString IFACE = u"org.kde.kdeconnect.device.conversations"_s;
static constexpr int PAGE = 30;

Messages::Messages(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<Number>();
    m_publish.setSingleShot(true);
    m_publish.setInterval(30); // they come one by one
    connect(&m_publish, &QTimer::timeout, this, &Messages::publish);
    m_settle.setSingleShot(true);
    m_settle.setInterval(200);
    connect(&m_settle, &QTimer::timeout, this, [this] {
        if (m_current >= 0)
            m_more = m_all.value(m_current).size() > m_before; // nothing new: that was the first message
        setBusy(false);
        publish();
    });
    m_patience.setSingleShot(true);
    m_patience.setInterval(8000);
    connect(&m_patience, &QTimer::timeout, this, [this] { setBusy(false); });
}

void Messages::setDevice(const QString &device)
{
    if (device == m_device)
        return;
    auto bus = QDBusConnection::sessionBus();
    if (!m_device.isEmpty())
        bus.disconnect(SERVICE, DEVICES + m_device, IFACE, QString(), this, SLOT(received(QDBusMessage)));
    m_device = device;
    m_all.clear();
    m_contacts.clear();
    open(-1);
    publish();
    Q_EMIT deviceChanged();
    if (device.isEmpty())
        return;
    bus.connect(SERVICE, DEVICES + device, IFACE, QString(), this, SLOT(received(QDBusMessage)));
    readContacts();
    refresh();
}

void Messages::refresh()
{
    if (m_device.isEmpty())
        return;
    setBusy(true);
    // what the daemon has, and then what the phone has
    auto ask = QDBusMessage::createMethodCall(SERVICE, DEVICES + m_device, IFACE, u"activeConversations"_s);
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(ask), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, device = m_device](QDBusPendingCallWatcher *watcher) {
        watcher->deleteLater();
        const QDBusPendingReply<QVariantList> reply = *watcher;
        if (reply.isError() || device != m_device)
            return;
        for (const QVariant &item : reply.value())
            add(parse(item.value<QDBusArgument>()));
        m_publish.start();
    });
    call(u"requestAllConversationThreads"_s, {});
}

void Messages::call(const QString &method, const QVariantList &arguments)
{
    if (m_device.isEmpty())
        return;
    auto message = QDBusMessage::createMethodCall(SERVICE, DEVICES + m_device, IFACE, method);
    message.setArguments(arguments);
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *watcher) {
        watcher->deleteLater();
        if (watcher->isError()) {
            setBusy(false);
            Q_EMIT failed(watcher->error().message());
        }
    });
}

Messages::Message Messages::parse(const QDBusArgument &data)
{
    Message message;
    int event = 0;
    qint64 sim = 0;
    if (data.currentType() != QDBusArgument::StructureType)
        return message;
    data.beginStructure();
    data >> event >> message.body;
    data.beginArray();
    while (!data.atEnd()) {
        QString number;
        data.beginStructure();
        data >> number;
        data.endStructure();
        message.numbers.append(number);
    }
    data.endArray();
    data >> message.date >> message.type >> message.read >> message.thread >> message.id >> sim;
    data.beginArray();
    while (!data.atEnd()) {
        qint64 part = 0;
        QString kind, thumbnail, name;
        data.beginStructure();
        data >> part >> kind >> thumbnail >> name;
        data.endStructure();
        message.files.append(QVariantMap{{u"part"_s, part}, {u"kind"_s, kind}, {u"name"_s, name},
                                         {u"image"_s, thumbnail.isEmpty() ? QString() : "data:image/png;base64,"_L1 + thumbnail.simplified().remove(u' ')}});
    }
    data.endArray();
    data.endStructure();
    return message;
}

void Messages::add(const Message &message)
{
    if (message.date)
        m_all[message.thread].insert({message.date, message.id}, message);
}

void Messages::received(const QDBusMessage &message)
{
    const QString name = message.member();
    const QVariantList arguments = message.arguments();
    if (name == "conversationCreated"_L1 || name == "conversationUpdated"_L1) {
        const auto wrapped = arguments.value(0).value<QDBusVariant>();
        add(parse(wrapped.variant().value<QDBusArgument>()));
        m_publish.start();
        if (m_busy && m_current >= 0 && m_all.value(m_current).size() >= m_asked) // the daemon had them all
            m_settle.start();
    } else if (name == "conversationLoaded"_L1) {
        // The phone answered. What it brought comes right after, one message at a time.
        if (m_current < 0 || arguments.value(0).toLongLong() == m_current)
            m_settle.start();
    } else if (name == "conversationRemoved"_L1) {
        m_all.remove(arguments.value(0).toLongLong());
        m_publish.start();
    } else if (name == "attachmentReceived"_L1) {
        Q_EMIT fetched(arguments.value(0).toString());
    }
}

void Messages::open(qlonglong thread)
{
    if (thread == m_current)
        return;
    m_current = thread;
    m_asked = 0;
    m_more = false;
    m_messages.clear();
    Q_EMIT currentChanged();
    Q_EMIT messagesChanged();
    if (thread < 0) {
        setBusy(false);
        return;
    }
    publish();
    older();
}

void Messages::older()
{
    if (m_current < 0)
        return;
    m_before = m_all.value(m_current).size();
    m_asked = m_before + PAGE;
    setBusy(true);
    call(u"requestConversation"_s, {m_current, 0, m_asked});
}

void Messages::send(const QString &text, const QStringList &files)
{
    if (m_current < 0 || (text.trimmed().isEmpty() && files.isEmpty()))
        return;
    call(u"replyToConversation"_s, {m_current, text, QVariant(QVariantList(files.begin(), files.end()))});
}

void Messages::sendTo(const QString &number, const QString &text)
{
    call(u"sendWithoutConversation"_s, {QVariant(QVariantList{QVariant::fromValue(Number{number})}), text, QVariant(QVariantList())});
}

void Messages::fetch(qlonglong part, const QString &name)
{
    call(u"requestAttachmentFile"_s, {part, name});
}

void Messages::setBusy(bool busy)
{
    busy ? m_patience.start() : m_patience.stop();
    if (busy == m_busy)
        return;
    m_busy = busy;
    Q_EMIT busyChanged();
}

void Messages::publish()
{
    QVariantList threads;
    for (const auto &thread : std::as_const(m_all)) {
        if (thread.isEmpty())
            continue;
        const Message &last = thread.last();
        QStringList names;
        for (const QString &number : last.numbers)
            names.append(nameOf(number));
        threads.append(QVariantMap{{u"id"_s, last.thread}, {u"title"_s, names.join(u", "_s)}, {u"numbers"_s, last.numbers}, {u"body"_s, last.body}, {u"date"_s, double(last.date)},
                                   {u"mine"_s, last.type != 1}, {u"unread"_s, last.type == 1 && !last.read}, {u"files"_s, last.files.size()}});
    }
    std::sort(threads.begin(), threads.end(), [](const QVariant &a, const QVariant &b) { return a.toMap().value(u"date"_s).toDouble() > b.toMap().value(u"date"_s).toDouble(); });
    if (threads != m_threads) {
        m_threads = threads;
        Q_EMIT threadsChanged();
    }

    QVariantList messages;
    const auto current = m_all.value(m_current);
    for (auto it = current.end(); it != current.begin();) {
        const Message &message = *--it;
        messages.append(QVariantMap{{u"id"_s, message.id}, {u"body"_s, message.body}, {u"date"_s, double(message.date)}, {u"mine"_s, message.type != 1}, {u"failed"_s, message.type == 5}, {u"files"_s, message.files}});
    }
    m_messages = messages;
    Q_EMIT messagesChanged();
}

static QString digits(const QString &number)
{
    QString result;
    for (const QChar c : number)
        if (c.isDigit())
            result.append(c);
    return result;
}

QString Messages::nameOf(const QString &number) const
{
    const QString wanted = digits(number);
    for (const auto &[name, known] : m_contacts) {
        const QString other = digits(known);
        // the same number may come with or without the codes of the country and the area
        if (wanted == other || (wanted.size() >= 8 && other.size() >= 8 && wanted.right(8) == other.right(8)))
            return name;
    }
    return number;
}

QVariantList Messages::contacts(const QString &filter) const
{
    QVariantList found;
    const QString numbers = digits(filter);
    for (const auto &[name, number] : m_contacts)
        if (name.contains(filter, Qt::CaseInsensitive) || (!numbers.isEmpty() && digits(number).contains(numbers)))
            found.append(QVariantMap{{u"name"_s, name}, {u"number"_s, number}});
    return found;
}

// The contacts plugin leaves here a vCard for each contact of the phone
void Messages::readContacts()
{
    const QDir folder(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/kpeoplevcard/kdeconnect-"_L1 + m_device);
    for (const QString &entry : folder.entryList({u"*.vcf"_s}, QDir::Files)) {
        QFile file(folder.filePath(entry));
        if (!file.open(QIODevice::ReadOnly) || file.size() > 4'000'000)
            continue;
        QByteArray text = file.readAll().replace("\r\n", "\n");
        text.replace("=\n", "").replace("\n ", ""); // long lines are folded
        QString name;
        QStringList numbers;
        for (const QByteArray &line : text.split('\n')) {
            const qsizetype colon = line.indexOf(':');
            if (colon < 0)
                continue;
            const QByteArray key = line.first(colon).toUpper();
            QByteArray value = line.sliced(colon + 1).trimmed();
            if (key.contains("QUOTED-PRINTABLE"))
                value = QByteArray::fromPercentEncoding(value, '=');
            const QByteArray field = key.split(';').first().split('.').last();
            if (field == "FN")
                name = QString::fromUtf8(value).replace("\\,"_L1, ","_L1);
            else if (field == "TEL")
                numbers.append(QString::fromUtf8(value).remove("tel:"_L1));
        }
        for (const QString &number : std::as_const(numbers))
            if (!name.isEmpty())
                m_contacts.append({name, number});
    }
    std::sort(m_contacts.begin(), m_contacts.end(), [](const auto &a, const auto &b) { return a.first.localeAwareCompare(b.first) < 0; });
}
