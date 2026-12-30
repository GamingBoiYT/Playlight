import QtQuick 2.15
import QtQuick.Controls 2.15

import ComputerModel 1.0
import ComputerManager 1.0
import StreamingPreferences 1.0
import Playlight 1.0

import "pl"

Item {
    id: pcGrid
    objectName: qsTr("Computers")

    property ComputerModel computerModel: createModel()

    StackView.onActivated: {
        ComputerManager.computerAddCompleted.connect(addComplete)
        focusFirst()
    }
    StackView.onDeactivating: ComputerManager.computerAddCompleted.disconnect(addComplete)

    function createModel() {
        var model = Qt.createQmlObject('import ComputerModel 1.0; ComputerModel {}', pcGrid, '')
        model.initialize(ComputerManager)
        model.pairingCompleted.connect(pairingComplete)
        model.connectionTestCompleted.connect(testComplete)
        return model
    }

    function focusFirst() {
        var card = cards.itemAt(0)
        if (card) card.focusPrimary()
    }

    function pairingComplete(error) {
        if (!pairing.visible) return
        pairing.close()
        if (error !== undefined) notice.ask(qsTr("Pairing failed"), error, qsTr("OK"), null)
    }

    function addComplete(success, detectedPortBlocking) {
        if (!success) notice.ask(qsTr("Couldn't find that PC"),
                                 qsTr("Check the address, and that the PC is on and running Vibepollo, Apollo or Sunshine."),
                                 qsTr("OK"), null)
    }

    function testComplete(result, blockedPorts) {
        notice.ask(qsTr("Network test"),
                   result === 0 ? qsTr("Nothing on this network appears to be blocking streaming.")
                   : result === -1 ? qsTr("The test couldn't run. Check the internet connection.")
                   : qsTr("These ports look blocked:") + "\n" + blockedPorts, qsTr("OK"), null)
    }

    function openApps(uuid, name, autoStart) {
        if (pcGrid.StackView.status !== StackView.Active) return
        stackView.push("qrc:/gui/AppView.qml", {"computerUuid": uuid, "objectName": name, "autoStart": autoStart || 0})
    }

    function pair(index) {
        var pin = computerModel.generatePinString()
        computerModel.pairComputer(index, pin)
        pairing.ask(qsTr("Pair this computer"),
                    qsTr("On the PC, open the Vibepollo (or Sunshine) page, go to PIN and enter:") + "\n\n"
                    + pin.split("").join("  ") + "\n\n" + qsTr("This window closes by itself."),
                    qsTr("Hide"), null)
    }

    function wake(index, wakeable) {
        if (Playlight.link("wake") !== "") Playlight.openLink("wake", qsTr("Wake signal sent. Give the PC about a minute."))
        else if (wakeable) computerModel.wakeComputer(index)
        else window.toast(qsTr("Add a Wake PC link in Settings, or connect to the PC once while it is on."))
    }

    function switchMode(key, title) {
        if (Playlight.link(key) === "") {
            window.toast(qsTr("This button has no link yet. Add one in Settings."))
            return
        }
        notice.ask(qsTr("Switch to %1?").arg(title),
                   qsTr("This runs your %1 link. If it switches users on the PC, anything open there is closed.").arg(title),
                   qsTr("Switch"), function() { Playlight.openLink(key, qsTr("Switching the PC…")) })
    }

    function options(pc) {
        var names = [qsTr("Open apps"), qsTr("Wake PC"), qsTr("Game Mode"), qsTr("Work Mode"),
                     qsTr("Rename"), qsTr("Test network"), qsTr("Details"), qsTr("Remove")]
        sheet.pick(pc.name, names, -1, function(i) {
            if (i === 0) openApps(pc.uuid, pc.name)
            else if (i === 1) wake(pc.row, pc.wakeable)
            else if (i === 2) switchMode("game", qsTr("Game Mode"))
            else if (i === 3) switchMode("work", qsTr("Work Mode"))
            else if (i === 4) notice.askText(qsTr("New name"), pc.name, qsTr("Save"), function(value) {
                if (value) computerModel.renameComputer(pc.uuid, value)
            })
            else if (i === 5) computerModel.testConnectionForComputer(pc.row)
            else if (i === 6) notice.ask(pc.name, pc.details, qsTr("OK"), null)
            else remove(pc)
        })
    }

    function remove(pc) {
        notice.ask(qsTr("Remove %1?").arg(pc.name), qsTr("You can add it again with the + button."),
                   qsTr("Remove"), function() { computerModel.deleteComputer(pc.uuid) })
    }

    Column {
        anchors.centerIn: parent
        spacing: Theme.px(24)
        visible: cards.count === 0
        PLText { text: qsTr("Looking for your computer…"); size: 34; font.weight: Font.DemiBold; anchors.horizontalCenter: parent.horizontalCenter }
        PLText { text: qsTr("Keep the PC on and on the same network, or press + to type its address."); size: 24; color: Theme.text2; anchors.horizontalCenter: parent.horizontalCenter }
    }

    Flickable {
        anchors.fill: parent
        contentWidth: Math.max(width, row.width + Theme.px(160))
        boundsBehavior: Flickable.StopAtBounds

        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -Theme.px(40)
            x: Math.max(Theme.px(80), (pcGrid.width - width) / 2)
            spacing: Theme.px(48)

            Repeater {
                id: cards
                model: computerModel
                onItemAdded: function(index, item) { if (index === 0) Qt.callLater(pcGrid.focusFirst) }

                PLCard {
                    id: card
                    width: Theme.px(1024)
                    height: Theme.px(400)

                    readonly property var pc: ({ "row": index, "uuid": model.uuid, "name": model.name,
                                                 "wakeable": model.wakeable, "details": model.details })
                    readonly property bool ready: model.online && model.paired
                    readonly property bool resumable: ready && (model.runningGame > 0 || Playlight.lastAppId(model.uuid) > 0)

                    function focusPrimary() { primary.forceActiveFocus(Qt.TabFocus) }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.RightButton
                        onClicked: pcGrid.options(card.pc)
                    }
                    Keys.onMenuPressed: pcGrid.options(card.pc)

                    Item {
                        id: tile
                        x: Theme.px(48); y: Theme.px(48)
                        width: Theme.px(302); height: Theme.px(302)
                        PLSurface { color: Theme.control; radius: Theme.px(32) }
                        PLIcon { name: "desktop_tower"; size: Theme.px(168); anchors.centerIn: parent }
                    }

                    Column {
                        anchors { left: tile.right; leftMargin: Theme.px(48); right: parent.right; rightMargin: Theme.px(48); top: tile.top }
                        spacing: Theme.px(18)
                        PLText { text: model.name; size: 52; font.weight: Font.DemiBold; width: parent.width }
                        Row {
                            spacing: Theme.px(14)
                            Rectangle {
                                width: Theme.px(12); height: width; radius: width / 2
                                color: model.online ? Theme.ok : Theme.off
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            PLText {
                                text: model.statusUnknown ? qsTr("Checking…") : !model.online ? qsTr("Offline")
                                      : !model.paired ? qsTr("Online · not paired yet")
                                      : model.runningGame > 0 ? qsTr("Online · running now") : qsTr("Online")
                                size: 25; color: Theme.text2
                            }
                        }
                        PLText {
                            text: Playlight.lastAppName(model.uuid) !== "" ? qsTr("Last played: %1").arg(Playlight.lastAppName(model.uuid))
                                                                           : qsTr("Right-click or press Menu for more options")
                            size: 25; color: Theme.text2; width: parent.width
                        }
                    }

                    Row {
                        anchors { left: tile.right; leftMargin: Theme.px(48); right: parent.right; rightMargin: Theme.px(48); bottom: tile.bottom }
                        spacing: Theme.px(24)
                        PLButton {
                            id: primary
                            width: (parent.width - parent.spacing) / 2
                            primary: true
                            icon: card.ready ? "play" : model.online ? "check" : "power"
                            label: card.ready ? (card.resumable ? qsTr("Resume") : qsTr("Open"))
                                              : model.online ? qsTr("Pair") : qsTr("Wake PC")
                            onClicked: {
                                if (card.ready && model.runningGame > 0) {
                                    var session = computerModel.createSessionForCurrentGame(index)
                                    if (session) {
                                        stackView.push("qrc:/gui/StreamSegue.qml",
                                                       {"appName": Playlight.lastAppName(model.uuid) || model.name,
                                                        "session": session, "isResume": true})
                                    }
                                }
                                else if (card.ready) pcGrid.openApps(model.uuid, model.name, Playlight.lastAppId(model.uuid))
                                else if (model.online) pcGrid.pair(index)
                                else pcGrid.wake(index, model.wakeable)
                            }
                        }
                        PLButton {
                            width: (parent.width - parent.spacing) / 2
                            icon: card.ready ? "squares_four" : model.online ? "x" : "game_controller"
                            label: card.ready ? qsTr("All apps") : model.online ? qsTr("Remove") : qsTr("Game Mode")
                            onClicked: {
                                if (card.ready) pcGrid.openApps(model.uuid, model.name)
                                else if (model.online) pcGrid.remove(card.pc)
                                else pcGrid.switchMode("game", qsTr("Game Mode"))
                            }
                        }
                    }
                }
            }
        }
    }

    PLSheet { id: sheet }
    PLPrompt { id: notice; cancel: confirm === qsTr("OK") ? "" : qsTr("Cancel") }
    PLPrompt { id: pairing; cancel: "" }
}
