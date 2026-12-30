import QtQuick 2.15
import QtQuick.Controls 2.15

// A centred list of choices; Escape (controller B) closes it
Popup {
    id: sheet
    property string title
    property var choices: []
    property int current: -1
    property var picked: null

    function pick(heading, list, selected, callback) {
        title = heading
        choices = list
        current = selected
        picked = callback
        open()
    }

    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    Overlay.modal: Rectangle { color: Theme.dark ? "#99000000" : "#66000000" }
    focus: true
    padding: Theme.px(16)
    width: Theme.px(720)
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: PLCard {}

    onOpened: {
        var item = repeater.itemAt(Math.max(0, current))
        if (item) item.forceActiveFocus(Qt.TabFocus)
    }
    onClosed: stackView.forceActiveFocus()

    Column {
        width: parent.width
        PLText {
            text: sheet.title
            size: 34
            font.weight: Font.DemiBold
            width: parent.width
            leftPadding: Theme.px(28)
            topPadding: Theme.px(16)
            bottomPadding: Theme.px(20)
        }
        Flickable {
            width: parent.width
            height: Math.min(list.height, Theme.px(560))
            contentHeight: list.height
            clip: true
            Column {
                id: list
                width: parent.width
                Repeater {
                    id: repeater
                    model: sheet.choices
                    PLRow {
                        width: list.width
                        label: modelData
                        checked: index === sheet.current
                        onClicked: {
                            var callback = sheet.picked
                            var chosen = index
                            sheet.close()
                            if (callback) callback(chosen)
                        }
                    }
                }
            }
        }
    }
}
