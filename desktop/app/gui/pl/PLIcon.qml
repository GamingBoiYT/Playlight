import QtQuick 2.15
import "Icons.js" as Icons

Image {
    property string name
    property color color: Theme.text
    property int size: Theme.px(36)
    width: size
    height: size
    sourceSize: Qt.size(size * 2, size * 2)
    source: name ? Icons.url(name, "" + color) : ""
}
