// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusMessage>
#include <QHash>
#include <QMap>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QtQmlIntegration/qqmlintegration.h>

class QDBusArgument;

// The text messages of a phone: its conversations, and the messages of the one that is open.
class Messages : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString device READ device WRITE setDevice NOTIFY deviceChanged) // empty while there is none to read
    Q_PROPERTY(QVariantList threads READ threads NOTIFY threadsChanged) // the newest first
    Q_PROPERTY(qlonglong current READ current NOTIFY currentChanged)
    Q_PROPERTY(QVariantList messages READ messages NOTIFY messagesChanged) // of the current one, the newest first
    Q_PROPERTY(bool more READ more NOTIFY messagesChanged) // whether the phone may have older ones
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)

public:
    explicit Messages(QObject *parent = nullptr);
    QString device() const { return m_device; }
    void setDevice(const QString &device);
    QVariantList threads() const { return m_threads; }
    qlonglong current() const { return m_current; }
    QVariantList messages() const { return m_messages; }
    bool more() const { return m_more; }
    bool busy() const { return m_busy; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void open(qlonglong thread); // -1 for none
    Q_INVOKABLE void older();
    Q_INVOKABLE void send(const QString &text, const QStringList &files);
    Q_INVOKABLE void sendTo(const QString &number, const QString &text);
    Q_INVOKABLE void fetch(qlonglong part, const QString &name); // answers with fetched
    Q_INVOKABLE QVariantList contacts(const QString &filter) const; // [{ name, number }]

Q_SIGNALS:
    void deviceChanged();
    void threadsChanged();
    void currentChanged();
    void messagesChanged();
    void busyChanged();
    void fetched(const QString &path);
    void failed(const QString &error);

private Q_SLOTS:
    void received(const QDBusMessage &message);

private:
    struct Message {
        QString body;
        QStringList numbers;
        qint64 date = 0, thread = 0;
        int type = 0, read = 1, id = 0;
        QVariantList files;
    };
    static Message parse(const QDBusArgument &argument);
    void add(const Message &message);
    void call(const QString &method, const QVariantList &arguments);
    void publish();
    void setBusy(bool busy);
    void readContacts();
    QString nameOf(const QString &number) const;

    QString m_device;
    QHash<qint64, QMap<std::pair<qint64, int>, Message>> m_all;
    QList<std::pair<QString, QString>> m_contacts; // name, number
    QVariantList m_threads, m_messages;
    qlonglong m_current = -1;
    int m_asked = 0, m_before = 0; // how many messages of the current one
    bool m_more = false, m_busy = false;
    QTimer m_publish, m_settle, m_patience;
};
