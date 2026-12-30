import QtQuick 2.15
import QtQuick.Controls 2.15

// Title, optional text or input box, and up to two buttons
Popup {
    id: prompt
    property string title
    property string body
    property bool input: false
    property string confirm: qsTr("OK")
    property string cancel: qsTr("Cancel")
    property var accepted: null

    function ask(heading, text, button, callback) {
        title = heading; body = text; input = false; confirm = button; accepted = callback
        open()
    }
    function askText(heading, value, button, callback) {
        title = heading; body = ""; input = true; confirm = button; accepted = callback
        field.text = value
        open()
    }
    function accept() {
        var callback = accepted
        var value = field.text.trim()
        close()
        if (callback) callback(value)
    }

    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    Overlay.modal: Rectangle { color: Theme.dark ? "#99000000" : "#66000000" }
    focus: true
    padding: Theme.px(36)
    width: Theme.px(input ? 960 : 780)
    closePolicy: Popup.CloseOnEscape
    background: PLCard {}
    onOpened: (input ? field : (cancel ? no : yes)).forceActiveFocus(Qt.TabFocus)
    onClosed: stackView.forceActiveFocus()

    Column {
        width: parent.width
        spacing: Theme.px(28)
        PLText { text: prompt.title; size: 34; font.weight: Font.DemiBold; width: parent.width; wrapMode: Text.Wrap }
        PLText { visible: text !== ""; text: prompt.body; size: 25; color: Theme.text2; width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.3 }
        TextField {
            id: field
            visible: prompt.input
            width: parent.width
            height: Theme.px(84)
            font.family: Theme.font
            font.pixelSize: Theme.px(26)
            color: Theme.text
            leftPadding: Theme.px(24)
            selectByMouse: true
            background: Item { PLSurface { color: Theme.control; radius: Theme.px(18); ring: field.activeFocus ? Theme.accent : "transparent" } }
            onAccepted: prompt.accept()
        }
        Row {
            width: parent.width
            spacing: Theme.px(24)
            PLButton {
                id: no
                visible: prompt.cancel !== ""
                width: (parent.width - parent.spacing) / 2
                label: prompt.cancel
                onClicked: prompt.close()
            }
            PLButton {
                id: yes
                width: prompt.cancel !== "" ? (parent.width - parent.spacing) / 2 : parent.width
                label: prompt.confirm
                primary: true
                onClicked: prompt.accept()
            }
        }
    }
}
