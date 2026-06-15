import QtQuick
import ".."
import "../atoms"

Rectangle {
    id: root
    visible: false
    z: Theme.zTooltip
    width: Math.min(tipText.implicitWidth + 28, 400)
    height: tipText.implicitHeight + 20
    radius: Theme.radiusSm
    layer.enabled: true
    layer.effect: ThemeElevatedShadow {
        tier: "popup"
    }
    color: Theme.surfaceCard
    border.width: 1
    border.color: Theme.borderSubtle

    property string text: ""

    Text {
        id: tipText
        anchors.centerIn: parent
        width: Math.min(implicitWidth, 372)
        text: root.text
        color: Theme.textBright
        font.family: Theme.fontUI
        font.pixelSize: Theme.fontPx(0)
        font.weight: Font.Medium
        wrapMode: Text.Wrap
    }

    function show(txt, mx, my) {
        text = txt
        var px = mx + 15
        var py = my + 15
        if (px + width > (parent ? parent.width : 1200)) px = mx - width - 15
        if (py + height > (parent ? parent.height : 800)) py = my - height - 15
        x = px
        y = py
        visible = true
    }
    function hide() {
        visible = false
    }
}
