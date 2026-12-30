pragma Singleton
import QtQuick 2.15
import Playlight 1.0

QtObject {
    // Set by main.qml from the window size; all sizes are written for a 1600 x 900 window
    property real u: 0.8
    function px(v) { return Math.round(v * u) }

    readonly property bool dark: Playlight.dark
    readonly property color bg: dark ? "#1c1c1e" : "#f5f5f7"
    readonly property color text: dark ? "#f5f5f7" : "#1d1d1f"
    readonly property color text2: dark ? "#aeaeb2" : "#55555a"
    readonly property color card: dark ? "#2a2a2c" : "#ffffff"
    readonly property color edge: dark ? "#12ffffff" : "#0d000000"
    readonly property color control: dark ? "#3a3a3c" : "#ececee"
    readonly property color accent: dark ? "#f5f5f7" : "#3d5cb8"
    readonly property color onAccent: dark ? "#1c1c1e" : "#ffffff"
    readonly property color ok: dark ? "#4ad17a" : "#1f8a47"
    readonly property color off: dark ? "#77777c" : "#9a9aa0"
    readonly property color danger: dark ? "#ff7b74" : "#c42b22"
    readonly property string font: "Inter"
}
