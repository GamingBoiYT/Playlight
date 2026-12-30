import QtQuick 2.15

// Icon and label button; also used icon-only for the toolbar
Item {
    id: button
    property string icon
    property string label
    property bool primary: false
    property color fill: primary ? Theme.accent : Theme.control
    property color ink: primary ? Theme.onAccent : Theme.text

    signal clicked()

    implicitHeight: Theme.px(label ? 80 : 72)
    implicitWidth: label ? row.implicitWidth + Theme.px(56) : Theme.px(72)
    activeFocusOnTab: true
    scale: activeFocus || mouse.containsMouse ? 1.03 : 1.0
    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }

    function activate() { if (visible && enabled) clicked() }

    PLSurface {
        color: button.fill
        radius: Theme.px(18)
        ring: button.activeFocus ? Theme.accent : "transparent"
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.px(14)
        PLIcon {
            visible: button.icon !== ""
            name: button.icon
            color: button.ink
            size: Theme.px(button.label ? 30 : 36)
            anchors.verticalCenter: parent.verticalCenter
        }
        PLText {
            visible: button.label !== ""
            text: button.label
            color: button.ink
            size: 28
            font.weight: Font.DemiBold
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.activate()
    }
    Keys.onReturnPressed: activate()
    Keys.onEnterPressed: activate()
    Keys.onSpacePressed: activate()
    Keys.onRightPressed: nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocus)
    Keys.onLeftPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.TabFocus)
}
