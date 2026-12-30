import QtQuick 2.15

// A settings row: label on the left, value on the right
Item {
    id: row
    property string label
    property string value
    property bool checked: false
    signal clicked()

    height: Theme.px(80)
    activeFocusOnTab: true

    PLSurface {
        pad: Theme.px(2)
        color: row.activeFocus || mouse.containsMouse ? Theme.control : "transparent"
        radius: Theme.px(18)
        edge: row.activeFocus ? Theme.accent : "transparent"
    }
    PLText {
        anchors { left: parent.left; leftMargin: Theme.px(28); verticalCenter: parent.verticalCenter; right: valueText.left; rightMargin: Theme.px(16) }
        text: row.label
        size: 26
    }
    PLText {
        id: valueText
        anchors { right: row.checked ? check.left : parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
        width: Math.min(implicitWidth, parent.width * 0.5)
        text: row.value
        color: Theme.text2
        size: 24
    }
    PLIcon {
        id: check
        visible: row.checked
        name: "check"
        size: Theme.px(30)
        anchors { right: parent.right; rightMargin: Theme.px(28); verticalCenter: parent.verticalCenter }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: row.clicked()
    }
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()
    Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocus)
    Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.TabFocus)
}
