import QtQuick
import ".."
import "../atoms"

Rectangle {
    id: toast
    property string text: ""
    property bool isError: false

    width: Math.min(tipText.implicitWidth + 40, 400)
    height: tipText.implicitHeight + 28
    radius: Theme.radiusMd
    layer.enabled: true
    layer.effect: ThemeElevatedShadow {
        tier: "popup"
    }
    color: Theme.surfaceCard
    border.width: 1
    border.color: Theme.borderSubtle

    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 4
        radius: Theme.radiusMd
        color: toast.isError ? Theme.errColor : Theme.okColor
    }

    Text {
        id: tipText
        z: 2
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        verticalAlignment: Text.AlignVCenter
        text: toast.text
        color: Theme.textBright
        font.pixelSize: Theme.fontPx(1)
        font.weight: Font.DemiBold
        wrapMode: Text.Wrap
    }

    x: width
    Component.onCompleted: {
        x = 0
    }
    Behavior on x {
        NumberAnimation {
            duration: 300
            easing.type: Easing.OutCubic
        }
    }

    Timer {
        interval: 3000
        running: true
        onTriggered: hideAnim.start()
    }

    NumberAnimation {
        id: hideAnim
        target: toast
        property: "x"
        to: toast.width
        duration: 300
        onFinished: toast.destroy()
    }
}
