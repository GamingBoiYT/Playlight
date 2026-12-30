import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.3
import QtQuick.Window 2.2
import QtQuick.Controls.Material 2.2
import Playlight 1.0

import ComputerManager 1.0
import StreamingPreferences 1.0
import SystemProperties 1.0
import SdlGamepadKeyNavigation 1.0

import "pl"

ApplicationWindow {
    property bool pollingActive: false

    // Set by SettingsView to force the back operation to pop all
    // pages except the initial view. This is required when doing
    // a retranslate() because AppView breaks for some reason.
    property bool clearOnBack: false

    id: window
    width: 1280
    height: 720
    minimumWidth: 800
    minimumHeight: 480
    title: "Playlight"
    color: Theme.bg
    font.family: Theme.font

    Material.theme: Playlight.dark ? Material.Dark : Material.Light
    Material.background: Theme.card
    Material.accent: Theme.accent

    Binding { target: Theme; property: "u"; value: Math.max(0.5, Math.min(window.width / 1600, window.height / 900)) }

    function toast(text) {
        toastText.text = text
        toastBox.visible = true
        toastTimer.restart()
    }

    Connections {
        target: Playlight
        function onMessage(text) { window.toast(text) }
    }

    // This function runs prior to creation of the initial StackView item
    function doEarlyInit() {
        // Override the background color to Material 2 colors for Qt 6.5+
        // in order to improve contrast between GFE's placeholder box art
        // and the background of the app grid.
        SdlGamepadKeyNavigation.enable()
    }

    Component.onCompleted: {
        Playlight.checkForUpdates(false)

        // Show the window according to the user's preferences
        if (SystemProperties.hasDesktopEnvironment) {
            if (StreamingPreferences.uiDisplayMode == StreamingPreferences.UI_MAXIMIZED) {
                window.showMaximized()
            }
            else if (StreamingPreferences.uiDisplayMode == StreamingPreferences.UI_FULLSCREEN) {
                window.showFullScreen()
            }
            else {
                window.show()
            }
        } else {
            window.showFullScreen()
        }

        if (isGuiLaunch) {
            // Display any modal dialogs for configuration warnings
            if (StreamingPreferences.configurationWarnings) {
                // Hardware acceleration and unmapped gamepads are checked asynchronously
                SystemProperties.hasHardwareAccelerationChanged.connect(hasHardwareAccelerationChanged)
                SystemProperties.unmappedGamepadsChanged.connect(hasUnmappedGamepadsChanged)
            }

            // We still need to load the remaining properties even if config warnings are disabled,
            // since some of them are used by the SettingsView to enable/disable certain options.
            SystemProperties.startAsyncLoad()
        }
    }

    function hasHardwareAccelerationChanged() {
        if (!SystemProperties.hasHardwareAcceleration && StreamingPreferences.videoDecoderSelection !== StreamingPreferences.VDS_FORCE_SOFTWARE) {
            noHwDecoderDialog.open()
        }
    }

    function hasUnmappedGamepadsChanged() {
        if (SystemProperties.unmappedGamepads) {
            unmappedGamepadDialog.unmappedGamepads = SystemProperties.unmappedGamepads
            unmappedGamepadDialog.open()
        }
    }

    function goBack() {
        if (stackView.busy) {
            return
        }

        if (clearOnBack) {
            // Pop all items except the first one
            stackView.pop(null)
            clearOnBack = false
        }
        else {
            stackView.pop()
        }
    }

    StackView {
        id: stackView
        anchors.fill: parent
        focus: true

        Component.onCompleted: {
            // Perform our early initialization before constructing
            // the initial view and pushing it to the StackView
            doEarlyInit()
            push(initialView)
        }

        onCurrentItemChanged: {
            // Ensure focus travels to the next view when going back
            if (currentItem) {
                currentItem.forceActiveFocus()
            }
        }

        Keys.onEscapePressed: {
            if (!toolBar.visible || stackView.busy) {
                return
            }

            if (depth > 1) {
                goBack()
            }
            else {
                quitConfirmationDialog.open()
            }
        }

        Keys.onBackPressed: {
            if (!toolBar.visible || stackView.busy) {
                return
            }

            if (depth > 1) {
                goBack()
            }
            else {
                quitConfirmationDialog.open()
            }
        }

        Keys.onMenuPressed: {
            settingsButton.activate()
        }

        // This is a keypress we've reserved for letting the
        // SdlGamepadKeyNavigation object tell us to show settings
        // when Menu is consumed by a focused control.
        Keys.onHangupPressed: {
            settingsButton.activate()
        }
    }

    // This timer keeps us polling for 5 minutes of inactivity
    // to allow the user to work with Moonlight on a second display
    // while dealing with configuration issues. This will ensure
    // machines come online even if the input focus isn't on Moonlight.
    Timer {
        id: inactivityTimer
        interval: 5 * 60000
        onTriggered: {
            if (!active && pollingActive) {
                ComputerManager.stopPollingAsync()
                pollingActive = false
            }
        }
    }

    onVisibleChanged: {
        // Polling is only managed from the window for a normal GUI launch;
        // CLI commands (stream/quit/pair) manage it via the ComputerSeeker.
        if (isGuiLaunch) {
            // When we become invisible while streaming is going on,
            // stop polling immediately.
            if (!visible) {
                inactivityTimer.stop()

                if (pollingActive) {
                    ComputerManager.stopPollingAsync()
                    pollingActive = false
                }
            }
            else if (active) {
                // When we become visible and active again, start polling
                inactivityTimer.stop()

                // Restart polling if it was stopped
                if (!pollingActive) {
                    ComputerManager.startPolling()
                    pollingActive = true
                }
            }
        }

        // Poll for gamepad input only when the window is in focus
        SdlGamepadKeyNavigation.notifyWindowFocus(visible && active)
    }

    onActiveChanged: {
        // Polling is only managed from the window for a normal GUI launch;
        // CLI commands (stream/quit/pair) manage it via the ComputerSeeker.
        if (isGuiLaunch) {
            if (active) {
                // Stop the inactivity timer
                inactivityTimer.stop()

                // Restart polling if it was stopped
                if (!pollingActive) {
                    ComputerManager.startPolling()
                    pollingActive = true
                }
            }
            else {
                // Start the inactivity timer to stop polling
                // if focus does not return within a few minutes.
                inactivityTimer.restart()
            }
        }

        // Poll for gamepad input only when the window is in focus
        SdlGamepadKeyNavigation.notifyWindowFocus(visible && active)
    }

    function navigateTo(url, objectType)
    {
        if (stackView.busy) {
            return
        }

        var existingItem = stackView.find(function(item, index) {
            return item instanceof objectType
        })

        if (existingItem !== null) {
            // Pop to the existing item
            stackView.pop(existingItem)
        }
        else {
            // Create a new item
            stackView.push(url)
        }
    }

    header: Item {
        id: toolBar
        height: visible ? Theme.px(160) : 0

        PLButton {
            id: backButton
            visible: stackView.depth > 1
            x: Theme.px(96); y: Theme.px(56)
            icon: "caret_left"
            fill: Theme.card
            onClicked: goBack()
            Keys.onDownPressed: stackView.currentItem.forceActiveFocus(Qt.TabFocus)
        }
        PLText {
            anchors { left: backButton.visible ? backButton.right : parent.left
                      leftMargin: backButton.visible ? Theme.px(32) : Theme.px(96)
                      right: tools.left; rightMargin: Theme.px(32)
                      verticalCenter: backButton.verticalCenter }
            text: stackView.currentItem ? stackView.currentItem.objectName : ""
            size: 52
            font.weight: Font.DemiBold
        }
        PLCard {
            id: tools
            // Settings has nothing to put here unless an update is waiting
            visible: toolRow.width > 0
            anchors { right: parent.right; rightMargin: Theme.px(96) }
            y: Theme.px(48)
            corner: 24
            width: toolRow.width + Theme.px(16)
            height: Theme.px(88)
            Row {
                id: toolRow
                x: Theme.px(8); y: Theme.px(8)
                spacing: Theme.px(8)
                PLButton {
                    visible: Playlight.updateReady
                    icon: "arrows_clockwise"
                    label: ""
                    primary: true
                    onClicked: Playlight.restartToUpdate()
                    ToolTip.visible: hover.hovered
                    ToolTip.text: qsTr("Restart to update to %1").arg(Playlight.updateVersion)
                    HoverHandler { id: hover }
                }
                PLButton {
                    id: addPcButton
                    visible: stackView.currentItem instanceof PcView
                    icon: "plus"
                    fill: "transparent"
                    onClicked: addPcDialog.askText(qsTr("Add a computer"), "", qsTr("Add"), function(value) {
                        if (value) ComputerManager.addNewHostManually(value)
                    })
                    Keys.onDownPressed: stackView.currentItem.forceActiveFocus(Qt.TabFocus)
                    Shortcut { sequence: StandardKey.New; enabled: addPcButton.visible; onActivated: addPcButton.activate() }
                }
                PLButton {
                    id: settingsButton
                    visible: !(stackView.currentItem instanceof SettingsView)
                    icon: "gear_six"
                    fill: "transparent"
                    onClicked: navigateTo("qrc:/gui/SettingsView.qml", SettingsView)
                    Keys.onDownPressed: stackView.currentItem.forceActiveFocus(Qt.TabFocus)
                    Shortcut { sequence: StandardKey.Preferences; enabled: settingsButton.visible; onActivated: settingsButton.activate() }
                }
            }
        }
    }

    Item {
        id: toastBox
        visible: false
        parent: Overlay.overlay
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.px(24) }
        width: Math.min(toastText.implicitWidth + Theme.px(64), parent.width - Theme.px(64))
        height: Theme.px(68)
        PLCard { anchors.fill: parent; corner: 18; fill: Theme.control }
        PLText { id: toastText; anchors.centerIn: parent; width: parent.width - Theme.px(48); size: 24; horizontalAlignment: Text.AlignHCenter }
        Timer { id: toastTimer; interval: 4500; onTriggered: toastBox.visible = false }
    }

    ErrorMessageDialog {
        id: noHwDecoderDialog
        text: qsTr("No functioning hardware accelerated video decoder was detected by Playlight. " +
                   "Your streaming performance may be severely degraded in this configuration.")
        helpText: qsTr("Click the Help button for more information on solving this problem.")
        helpUrl: "https://github.com/moonlight-stream/moonlight-docs/wiki/Fixing-Hardware-Decoding-Problems"
    }

    ErrorMessageDialog {
        id: unmappedGamepadDialog
        property string unmappedGamepads : ""
        text: qsTr("Playlight detected gamepads without a mapping:") + "\n" + unmappedGamepads
        helpTextSeparator: "\n\n"
        helpText: qsTr("Click the Help button for information on how to map your gamepads.")
        helpUrl: "https://github.com/moonlight-stream/moonlight-docs/wiki/Gamepad-Mapping"
    }

    // This dialog appears when quitting via keyboard or gamepad button
    NavigableMessageDialog {
        id: quitConfirmationDialog
        standardButtons: Dialog.Yes | Dialog.No
        text: qsTr("Are you sure you want to quit?")
        // For keyboard/gamepad navigation
        onAccepted: Qt.quit()
    }

    // HACK: This belongs in StreamSegue but keeping a dialog around after the parent
    // dies can trigger bugs in Qt 5.12 that cause the app to crash. For now, we will
    // host this dialog in a QML component that is never destroyed.
    //
    // To repro: Start a stream, cut the network connection to trigger the "Connection
    // terminated" dialog, wait until the app grid times out back to the PC grid, then
    // try to dismiss the dialog.
    ErrorMessageDialog {
        id: streamSegueErrorDialog

        property bool quitAfter: false

        onClosed: {
            if (quitAfter) {
                Qt.quit()
            }

            // StreamSegue assumes its dialog will be re-created each time we
            // start streaming, so fake it by wiping out the text each time.
            text = ""
        }
    }

    PLPrompt { id: addPcDialog }
}
