import QtQuick 2.15
import QtQuick.Controls 2.15

import AppModel 1.0
import ComputerManager 1.0
import Playlight 1.0

import "pl"

Item {
    id: appGrid

    property string computerUuid
    property AppModel appModel: createModel()
    property bool showHiddenGames
    property bool showGames
    property int autoStart: 0

    function computerLost() { stackView.pop() }

    function createModel() {
        var model = Qt.createQmlObject('import AppModel 1.0; AppModel {}', appGrid, '')
        model.initialize(ComputerManager, computerUuid, showHiddenGames)
        return model
    }

    StackView.onActivated: {
        appModel.computerLost.connect(computerLost)
        if (autoStart > 0) {
            var wanted = autoStart
            autoStart = 0
            for (var i = 0; i < cards.count; i++) {
                var card = cards.itemAt(i)
                if (card && card.appId === wanted) { card.focusCard(); card.launch(); return }
            }
        }
        focusBest()
    }
    StackView.onDeactivating: appModel.computerLost.disconnect(computerLost)

    function focusBest() {
        var last = Playlight.lastAppId(computerUuid)
        var chosen = null
        for (var i = 0; i < cards.count; i++) {
            var card = cards.itemAt(i)
            if (card && (chosen === null || card.appId === last || card.isRunning)) chosen = card
        }
        if (chosen) chosen.focusCard()
        else wakeButton.forceActiveFocus(Qt.TabFocus)
    }

    function iconFor(name) {
        var n = name.toLowerCase()
        if (n.indexOf("desktop") >= 0) return "monitor"
        if (/xbox|steam|playnite|game/.test(n)) return "game_controller"
        return "squares_four"
    }

    function launch(appId, name) {
        if (appGrid.StackView.status !== StackView.Active) return
        var running = appModel.getRunningAppId()
        if (running !== 0 && running !== appId) {
            quitRunning(appId, name)
            return
        }
        Playlight.setLastApp(computerUuid, appId, name)
        stackView.push("qrc:/gui/StreamSegue.qml", {
            "appName": name,
            "session": appModel.createSessionForApp(appId),
            "isResume": running === appId
        })
    }

    // nextId 0 means only quit
    function quitRunning(nextId, nextName) {
        var current = appModel.getRunningAppName()
        notice.ask(qsTr("Quit %1?").arg(current), qsTr("Anything unsaved will be lost."), qsTr("Quit"), function() {
            var params = {"appName": current, "quitRunningAppFn": function() { appModel.quitRunningApp() },
                          "nextAppName": null, "nextSession": null}
            if (nextId > 0) {
                var session = appModel.createSessionForApp(nextId)
                if (session !== null) {
                    Playlight.setLastApp(computerUuid, nextId, nextName)
                    params.nextAppName = nextName
                    params.nextSession = session
                }
            }
            stackView.push("qrc:/gui/QuitSegue.qml", params)
        })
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

    PLText {
        anchors.centerIn: parent
        visible: cards.count === 0
        text: qsTr("No apps to show yet.")
        size: 30
        color: Theme.text2
    }

    Flickable {
        id: flick
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: bar.top }
        contentWidth: Math.max(width, row.width + Theme.px(160))
        boundsBehavior: Flickable.StopAtBounds

        function reveal(item) {
            var left = item.x + row.x
            if (left < contentX) contentX = left - Theme.px(48)
            else if (left + item.width > contentX + width) contentX = left + item.width - width + Theme.px(48)
        }

        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(Theme.px(80), (appGrid.width - width) / 2)
            spacing: Theme.px(48)

            Repeater {
                id: cards
                model: appModel
                onItemAdded: function(index, item) { Qt.callLater(appGrid.focusBest) }

                Item {
                    id: card
                    readonly property int appId: model.appid
                    readonly property bool isRunning: model.running
                    readonly property string appName: model.name

                    width: Theme.px(400)
                    height: Theme.px(336)
                    activeFocusOnTab: true
                    scale: activeFocus || mouse.containsMouse ? 1.04 : 1.0
                    Behavior on scale { NumberAnimation { duration: 160 } }

                    function focusCard() { forceActiveFocus(Qt.TabFocus) }
                    function launch() { appGrid.launch(appId, appName) }
                    function options() {
                        sheet.pick(appName, isRunning ? [qsTr("Resume"), qsTr("Quit game")] : [qsTr("Start")], -1,
                                   function(i) { if (i === 0) launch(); else appGrid.quitRunning(0, "") })
                    }
                    onActiveFocusChanged: if (activeFocus) flick.reveal(card)

                    PLSurface {
                        color: Theme.card
                        radius: Theme.px(28)
                        shadow: true
                        edge: Theme.edge
                        ring: card.activeFocus ? Theme.accent : "transparent"
                    }
                    Column {
                        anchors { fill: parent; margins: Theme.px(32) }
                        Item {
                            width: Theme.px(112); height: width
                            anchors.horizontalCenter: parent.horizontalCenter
                            PLSurface { color: card.activeFocus ? Theme.accent : Theme.control; radius: Theme.px(24) }
                            PLIcon {
                                anchors.centerIn: parent
                                size: Theme.px(64)
                                name: appGrid.iconFor(model.name)
                                color: card.activeFocus ? Theme.onAccent : Theme.text
                            }
                        }
                        PLText {
                            text: model.name; size: 34; font.weight: Font.DemiBold
                            width: parent.width; horizontalAlignment: Text.AlignHCenter
                            topPadding: Theme.px(40)
                        }
                        PLText {
                            text: model.running ? qsTr("Running now") : " "
                            size: 23; color: Theme.ok
                            width: parent.width; horizontalAlignment: Text.AlignHCenter
                            topPadding: Theme.px(16)
                        }
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: function(event) { if (event.button === Qt.RightButton) card.options(); else card.launch() }
                        onPressAndHold: card.options()
                    }
                    Keys.onReturnPressed: launch()
                    Keys.onEnterPressed: launch()
                    Keys.onSpacePressed: launch()
                    Keys.onMenuPressed: options()
                    Keys.onRightPressed: nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocus)
                    Keys.onLeftPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.TabFocus)
                    Keys.onDownPressed: wakeButton.forceActiveFocus(Qt.TabFocus)
                }
            }
        }
    }

    PLCard {
        id: bar
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.px(64) }
        width: Theme.px(1024)
        height: Theme.px(112)
        Row {
            anchors { fill: parent; margins: Theme.px(16) }
            spacing: Theme.px(16)
            PLButton {
                id: wakeButton
                width: (parent.width - 2 * parent.spacing) / 3
                icon: "power"; label: qsTr("Wake PC")
                onClicked: {
                    if (Playlight.link("wake") !== "") Playlight.openLink("wake", qsTr("Wake signal sent. Give the PC about a minute."))
                    else window.toast(qsTr("Add a Wake PC link in Settings."))
                }
            }
            PLButton {
                width: (parent.width - 2 * parent.spacing) / 3
                icon: "game_controller"; label: qsTr("Game Mode")
                onClicked: appGrid.switchMode("game", qsTr("Game Mode"))
            }
            PLButton {
                width: (parent.width - 2 * parent.spacing) / 3
                icon: "briefcase"; label: qsTr("Work Mode")
                onClicked: appGrid.switchMode("work", qsTr("Work Mode"))
            }
        }
    }

    PLSheet { id: sheet }
    PLPrompt { id: notice }
}
