#pragma once

#include <QColor>
#include <QPainterPath>
#include <QQuickPaintedItem>

// A rounded rectangle with continuous (Apple-style) corners, an optional soft
// drop shadow and an optional focus ring. The item is larger than the shape by
// `margin` on every side so the shadow and ring have room.
class Squircle : public QQuickPaintedItem
{
    Q_OBJECT
    Q_PROPERTY(QColor color MEMBER m_Color NOTIFY changed)
    Q_PROPERTY(qreal radius MEMBER m_Radius NOTIFY changed)
    Q_PROPERTY(qreal margin MEMBER m_Margin NOTIFY changed)
    Q_PROPERTY(bool shadow MEMBER m_Shadow NOTIFY changed)
    Q_PROPERTY(QColor ring MEMBER m_Ring NOTIFY changed)
    Q_PROPERTY(QColor edge MEMBER m_Edge NOTIFY changed)

public:
    explicit Squircle(QQuickItem* parent = nullptr);

    void paint(QPainter* painter) override;

    static QPainterPath path(const QRectF& rect, qreal radius);

signals:
    void changed();

private:
    QColor m_Color = Qt::gray;
    qreal m_Radius = 18;
    qreal m_Margin = 0;
    bool m_Shadow = false;
    QColor m_Ring = Qt::transparent;
    QColor m_Edge = Qt::transparent;
};
