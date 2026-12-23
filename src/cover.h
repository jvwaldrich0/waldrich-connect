// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QColor>
#include <QImage>
#include <QQuickPaintedItem>
#include <QtQmlIntegration/qqmlintegration.h>
#include <QUrl>

// A picture with rounded corners, which also works without a GPU, and the color that stands out in it.
class Cover : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QUrl source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY radiusChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY sourceChanged)
    Q_PROPERTY(QColor tint READ tint NOTIFY sourceChanged)

public:
    explicit Cover(QQuickItem *parent = nullptr);
    QUrl source() const { return m_source; }
    void setSource(const QUrl &source);
    bool ready() const { return !m_image.isNull(); }
    QColor tint() const { return m_tint; }
    void paint(QPainter *painter) override;

Q_SIGNALS:
    void sourceChanged();
    void radiusChanged();

private:
    QUrl m_source;
    QImage m_image;
    QColor m_tint;
    qreal m_radius = 12;
};
