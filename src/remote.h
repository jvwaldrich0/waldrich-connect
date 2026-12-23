// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusMessage>
#include <QJSValue>
#include <QObject>
#include <QQmlParserStatus>
#include <QTimer>
#include <QVariantMap>
#include <QtQmlIntegration/qqmlintegration.h>

// One interface of the daemon: its properties, kept up to date, its signals and its methods.
// Nothing here waits for the answer, so a slow daemon never freezes the window.
class Remote : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    Q_INTERFACES(QQmlParserStatus)
    QML_ELEMENT
    Q_PROPERTY(QString path MEMBER m_path NOTIFY changed)
    Q_PROPERTY(QString iface MEMBER m_iface NOTIFY changed)
    Q_PROPERTY(bool on MEMBER m_on NOTIFY changed) // off while the device doesn't have it
    Q_PROPERTY(QVariantMap values READ values NOTIFY valuesChanged)

public:
    explicit Remote(QObject *parent = nullptr);
    QVariantMap values() const { return m_values; }
    void classBegin() override {}
    void componentComplete() override;

    // The signature is the one of D-Bus: a number of JavaScript has no type of its own.
    Q_INVOKABLE void call(const QString &method, const QString &signature = {}, const QVariantList &arguments = {}, const QJSValue &done = {});
    Q_INVOKABLE void set(const QString &property, const QVariant &value);
    Q_INVOKABLE void refresh();

    static QVariantList typed(const QString &signature, const QVariantList &arguments);
    static QVariant plain(const QVariant &value); // what QML can read

Q_SIGNALS:
    void changed();
    void valuesChanged();
    void emitted(const QString &name, const QVariantList &arguments);
    void failed(const QString &method, const QString &error);

private Q_SLOTS:
    void received(const QDBusMessage &message);

private:
    void attach();

    QString m_path, m_iface, m_boundPath, m_boundIface;
    bool m_on = true, m_complete = false;
    int m_round = 0; // answers of an older binding are ignored
    QVariantMap m_values;
    QTimer m_later;
};
