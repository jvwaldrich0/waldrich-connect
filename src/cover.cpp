// SPDX-License-Identifier: GPL-3.0-or-later
#include "cover.h"

#include <QImageReader>
#include <QPainter>
#include <QPainterPath>

Cover::Cover(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
    connect(this, &Cover::radiusChanged, this, [this] { update(); });
}

void Cover::setSource(const QUrl &source)
{
    if (source == m_source)
        return;
    m_source = source;
    m_image = {};
    m_tint = {};
    if (source.isLocalFile()) { // whatever comes from a device is only read from the disk, and in a limited size
        QImageReader reader(source.toLocalFile());
        reader.setAutoTransform(true);
        const QSize size = reader.size();
        if (size.isValid() && size.width() <= 8192 && size.height() <= 8192) {
            if (qMax(size.width(), size.height()) > 640)
                reader.setScaledSize(size.scaled(640, 640, Qt::KeepAspectRatio));
            m_image = reader.read();
        }
    }
    if (!m_image.isNull()) {
        const QImage tiny = m_image.scaled(24, 24, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_RGB32);
        qreal r = 0, g = 0, b = 0, sum = 0.001;
        for (int y = 0; y < tiny.height(); ++y)
            for (int x = 0; x < tiny.width(); ++x) {
                const QColor color = tiny.pixelColor(x, y);
                const qreal weight = color.hsvSaturationF() * color.valueF() + 0.01;
                r += color.redF() * weight;
                g += color.greenF() * weight;
                b += color.blueF() * weight;
                sum += weight;
            }
        m_tint = QColor::fromRgbF(qMin(1.0, r / sum), qMin(1.0, g / sum), qMin(1.0, b / sum));
    }
    update();
    Q_EMIT sourceChanged();
}

void Cover::paint(QPainter *painter)
{
    if (m_image.isNull())
        return;
    painter->setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
    const QRectF box = boundingRect();
    QPainterPath path;
    path.addRoundedRect(box, m_radius, m_radius);
    const QSizeF size = QSizeF(m_image.size()).scaled(box.size(), Qt::KeepAspectRatioByExpanding);
    const QRectF where(box.center() - QPointF(size.width() / 2, size.height() / 2), size);
    QBrush brush(m_image);
    QTransform fit;
    fit.translate(where.x(), where.y());
    fit.scale(size.width() / m_image.width(), size.height() / m_image.height());
    brush.setTransform(fit);
    painter->fillPath(path, brush);
}
