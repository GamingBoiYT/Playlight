import QtQuick 2.15

Item {
    property color fill: Theme.card
    property int corner: 28
    PLSurface {
        color: parent.fill
        radius: Theme.px(parent.corner)
        shadow: true
        edge: Theme.edge
    }
}
