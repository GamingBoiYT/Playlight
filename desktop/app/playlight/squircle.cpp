#include "squircle.h"

#include <QPainter>

Squircle::Squircle(QQuickItem* parent)
    : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
    connect(this, &Squircle::changed, this, [this]() { update(); });
}

QPainterPath Squircle::path(const QRectF& rect, qreal radius)
{
    // The control points Apple's continuous corners use
    const qreal k = qMax(0.0, qMin(radius, qMin(rect.width(), rect.height()) / 2 / 1.528665));
    const qreal l = rect.left(), t = rect.top(), r = rect.right(), b = rect.bottom();

    QPainterPath p;
    p.moveTo(l + 1.528665 * k, t);
    p.lineTo(r - 1.528665 * k, t);
    p.cubicTo(r - 1.088493 * k, t, r - 0.868407 * k, t, r - 0.669934 * k, t + 0.065496 * k);
    p.lineTo(r - 0.631494 * k, t + 0.074911 * k);
    p.cubicTo(r - 0.372824 * k, t + 0.169059 * k, r - 0.169059 * k, t + 0.372824 * k, r - 0.074911 * k, t + 0.631494 * k);
    p.cubicTo(r, t + 0.868407 * k, r, t + 1.088493 * k, r, t + 1.528665 * k);
    p.lineTo(r, b - 1.528665 * k);
    p.cubicTo(r, b - 1.088493 * k, r, b - 0.868407 * k, r - 0.065496 * k, b - 0.669934 * k);
    p.lineTo(r - 0.074911 * k, b - 0.631494 * k);
    p.cubicTo(r - 0.169059 * k, b - 0.372824 * k, r - 0.372824 * k, b - 0.169059 * k, r - 0.631494 * k, b - 0.074911 * k);
    p.cubicTo(r - 0.868407 * k, b, r - 1.088493 * k, b, r - 1.528665 * k, b);
    p.lineTo(l + 1.528665 * k, b);
    p.cubicTo(l + 1.088493 * k, b, l + 0.868407 * k, b, l + 0.669934 * k, b - 0.065496 * k);
    p.lineTo(l + 0.631494 * k, b - 0.074911 * k);
    p.cubicTo(l + 0.372824 * k, b - 0.169059 * k, l + 0.169059 * k, b - 0.372824 * k, l + 0.074911 * k, b - 0.631494 * k);
    p.cubicTo(l, b - 0.868407 * k, l, b - 1.088493 * k, l, b - 1.528665 * k);
    p.lineTo(l, t + 1.528665 * k);
    p.cubicTo(l, t + 1.088493 * k, l, t + 0.868407 * k, l + 0.065496 * k, t + 0.669934 * k);
    p.lineTo(l + 0.074911 * k, t + 0.631494 * k);
    p.cubicTo(l + 0.169059 * k, t + 0.372824 * k, l + 0.372824 * k, t + 0.169059 * k, l + 0.631494 * k, t + 0.074911 * k);
    p.cubicTo(l + 0.868407 * k, t, l + 1.088493 * k, t, l + 1.528665 * k, t);
    p.closeSubpath();
    return p;
}

void Squircle::paint(QPainter* painter)
{
    painter->setRenderHint(QPainter::Antialiasing);
    QRectF rect = boundingRect().adjusted(m_Margin, m_Margin, -m_Margin, -m_Margin);
    painter->setPen(Qt::NoPen);

    if (m_Shadow && m_Margin > 2) {
        // A soft shadow built from faint layers
        for (int i = 8; i >= 1; i--) {
            qreal spread = m_Margin * 0.6 * i / 8;
            painter->setBrush(QColor(0, 0, 0, m_Color.lightness() < 128 ? 11 : 4));
            painter->drawPath(path(rect.adjusted(-spread, -spread, spread, spread)
                                       .translated(0, m_Margin * 0.35), m_Radius + spread));
        }
    }

    painter->setBrush(m_Color);
    painter->drawPath(path(rect, m_Radius));

    if (m_Edge.alpha() > 0) {
        painter->setBrush(Qt::NoBrush);
        painter->setPen(QPen(m_Edge, 1));
        painter->drawPath(path(rect.adjusted(0.5, 0.5, -0.5, -0.5), m_Radius - 0.5));
    }

    if (m_Ring.alpha() > 0) {
        qreal out = qMin(m_Margin, 6.0) - 1.5;
        painter->setBrush(Qt::NoBrush);
        painter->setPen(QPen(m_Ring, 3));
        painter->drawPath(path(rect.adjusted(-out, -out, out, out), m_Radius + out));
    }
}
