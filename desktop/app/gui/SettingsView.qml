import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Window 2.15

import StreamingPreferences 1.0
import Playlight 1.0

import "pl"

Item {
    id: settings
    objectName: qsTr("Settings")

    StackView.onDeactivating: StreamingPreferences.save()

    function indexOf(list, value) {
        var i = list.indexOf(value)
        return i < 0 ? 0 : i
    }

    function host(url) {
        var match = /^https?:\/\/([^\/:?]+)/.exec(url)
        return match ? match[1] : qsTr("Not set")
    }

    component Section: Column {
        property string title
        default property alias rows: inner.data
        width: parent ? parent.width : 0
        spacing: Theme.px(14)
        PLText { text: title; size: 24; color: Theme.text2; font.weight: Font.DemiBold; leftPadding: Theme.px(32) }
        PLCard {
            width: parent.width
            height: inner.height + Theme.px(24)
            Column { id: inner; x: Theme.px(12); y: Theme.px(12); width: parent.width - Theme.px(24) }
        }
    }

    component Choice: PLRow {
        property var names: []
        property var values: []
        property var current
        property var apply
        width: parent.width
        value: names[settings.indexOf(values, current)] || ""
        onClicked: sheet.pick(label, names, settings.indexOf(values, current), function(i) { apply(values[i]) })
    }

    component Toggle: PLRow {
        property bool on
        property var apply
        width: parent.width
        value: on ? qsTr("On") : qsTr("Off")
        onClicked: apply(!on)
    }

    component Link: PLRow {
        property string key
        property string url: Playlight.link(key)
        width: parent.width
        value: settings.host(url)
        onClicked: prompt.askText(label, url, qsTr("Save"), function(text) {
            Playlight.setLink(key, text)
            url = Playlight.link(key)
        })
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: columns.height + Theme.px(96)
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}

        Row {
            id: columns
            x: (parent.width - width) / 2
            y: Theme.px(24)
            width: Math.min(settings.width - Theme.px(120), Theme.px(1500))
            spacing: Theme.px(48)

            Column {
                width: (parent.width - parent.spacing) / 2
                spacing: Theme.px(40)

                Section {
                    title: qsTr("Picture")
                    Choice {
                        label: qsTr("Resolution")
                        names: ["720p", "1080p", "1440p", "4K", qsTr("This screen")]
                        values: ["1280x720", "1920x1080", "2560x1440", "3840x2160",
                                 Math.round(Screen.width * Screen.devicePixelRatio) + "x" + Math.round(Screen.height * Screen.devicePixelRatio)]
                        current: StreamingPreferences.width + "x" + StreamingPreferences.height
                        apply: function(v) {
                            var parts = v.split("x")
                            StreamingPreferences.width = parseInt(parts[0])
                            StreamingPreferences.height = parseInt(parts[1])
                        }
                        Component.onCompleted: forceActiveFocus(Qt.TabFocus)
                    }
                    Choice {
                        label: qsTr("Frame rate")
                        names: ["30 fps", "60 fps", "90 fps", "120 fps", "144 fps", "240 fps"]
                        values: [30, 60, 90, 120, 144, 240]
                        current: StreamingPreferences.fps
                        apply: function(v) { StreamingPreferences.fps = v }
                    }
                    Choice {
                        label: qsTr("Bitrate")
                        names: values.map(function(v) { return v / 1000 + " Mbps" })
                        values: [10000, 20000, 40000, 60000, 80000, 100000, 150000]
                        current: StreamingPreferences.bitrateKbps
                        value: StreamingPreferences.bitrateKbps / 1000 + " Mbps"
                        apply: function(v) {
                            StreamingPreferences.autoAdjustBitrate = false
                            StreamingPreferences.bitrateKbps = v
                        }
                    }
                    Toggle { label: qsTr("Frame pacing"); on: StreamingPreferences.framePacing; apply: function(v) { StreamingPreferences.framePacing = v } }
                    Toggle { label: qsTr("V-Sync"); on: StreamingPreferences.enableVsync; apply: function(v) { StreamingPreferences.enableVsync = v } }
                    Choice {
                        label: qsTr("Video codec")
                        names: [qsTr("Automatic"), "HEVC", "AV1", "H.264"]
                        values: [StreamingPreferences.VCC_AUTO, StreamingPreferences.VCC_FORCE_HEVC,
                                 StreamingPreferences.VCC_FORCE_AV1, StreamingPreferences.VCC_FORCE_H264]
                        current: StreamingPreferences.videoCodecConfig
                        apply: function(v) { StreamingPreferences.videoCodecConfig = v }
                    }
                    Toggle { label: qsTr("HDR"); on: StreamingPreferences.enableHdr; apply: function(v) { StreamingPreferences.enableHdr = v } }
                    Toggle { label: qsTr("Statistics overlay"); on: StreamingPreferences.showPerformanceOverlay; apply: function(v) { StreamingPreferences.showPerformanceOverlay = v } }
                    Choice {
                        label: qsTr("Stream window")
                        names: [qsTr("Full screen"), qsTr("Borderless"), qsTr("Window")]
                        values: [StreamingPreferences.WM_FULLSCREEN, StreamingPreferences.WM_FULLSCREEN_DESKTOP, StreamingPreferences.WM_WINDOWED]
                        current: StreamingPreferences.windowMode
                        apply: function(v) { StreamingPreferences.windowMode = v }
                    }
                }
            }

            Column {
                width: (parent.width - parent.spacing) / 2
                spacing: Theme.px(40)

                Section {
                    title: qsTr("Appearance")
                    Choice {
                        label: qsTr("Theme")
                        names: [qsTr("System"), qsTr("Dark"), qsTr("Light")]
                        values: ["system", "dark", "light"]
                        current: Playlight.theme
                        apply: function(v) { Playlight.theme = v }
                    }
                }

                Section {
                    title: qsTr("Controller and sound")
                    Choice {
                        label: qsTr("Controller the PC sees")
                        names: [qsTr("Match my controller"), "DualSense", "Xbox Series"]
                        values: ["auto", "ps", "xbox"]
                        current: Playlight.setting("playlight/controllerType", "auto")
                        apply: function(v) { Playlight.setSetting("playlight/controllerType", v); current = v }
                    }
                    Choice {
                        label: qsTr("Audio")
                        names: [qsTr("Stereo"), qsTr("5.1 surround"), qsTr("7.1 surround")]
                        values: [StreamingPreferences.AC_STEREO, StreamingPreferences.AC_51_SURROUND, StreamingPreferences.AC_71_SURROUND]
                        current: StreamingPreferences.audioConfig
                        apply: function(v) { StreamingPreferences.audioConfig = v }
                    }
                    Toggle { label: qsTr("Play sound on the PC too"); on: StreamingPreferences.playAudioOnHost; apply: function(v) { StreamingPreferences.playAudioOnHost = v } }
                    Toggle { label: qsTr("Mouse for remote desktop"); on: StreamingPreferences.absoluteMouseMode; apply: function(v) { StreamingPreferences.absoluteMouseMode = v } }
                    Toggle { label: qsTr("Swap A/B and X/Y"); on: StreamingPreferences.swapFaceButtons; apply: function(v) { StreamingPreferences.swapFaceButtons = v } }
                }

                Section {
                    title: qsTr("PC buttons")
                    Link { label: qsTr("Wake PC link"); key: "wake" }
                    Link { label: qsTr("Game Mode link"); key: "game" }
                    Link { label: qsTr("Work Mode link"); key: "work" }
                }

                Section {
                    title: qsTr("About")
                    PLRow {
                        width: parent.width
                        label: qsTr("Version %1").arg(Playlight.version)
                        value: Playlight.updateReady ? qsTr("Restart to update") : qsTr("Check for updates")
                        onClicked: Playlight.updateReady ? Playlight.restartToUpdate() : Playlight.checkForUpdates(true)
                    }
                }
            }
        }
    }

    PLSheet { id: sheet }
    PLPrompt { id: prompt }
}
