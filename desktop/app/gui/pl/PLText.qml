import QtQuick 2.15

Text {
    property int size: 28
    color: Theme.text
    font.family: Theme.font
    font.pixelSize: Theme.px(size)
    textFormat: Text.PlainText
    elide: Text.ElideRight
    renderType: Text.NativeRendering
}
