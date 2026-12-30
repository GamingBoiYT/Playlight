import QtQuick 2.15
import Playlight 1.0

// A squircle background that fills its parent, with room around it for shadow and ring
Squircle {
    property real pad: Theme.px(shadow ? 24 : 8)
    anchors.fill: parent
    anchors.margins: -pad
    margin: pad
}
