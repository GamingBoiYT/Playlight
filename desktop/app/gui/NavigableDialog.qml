import QtQuick 2.0
import QtQuick.Controls 2.5

import "pl"

Dialog {
    modal: true
    Overlay.modal: Rectangle { color: Theme.dark ? "#99000000" : "#66000000" }
    background: PLCard {}
    padding: Theme.px(28)
    anchors.centerIn: Overlay.overlay

    onClosed: {
        // We must force focus back to the last item. If we don't,
        // gamepad and keyboard navigation will break after a
        // dialog appears.
        stackView.forceActiveFocus()
    }
}
