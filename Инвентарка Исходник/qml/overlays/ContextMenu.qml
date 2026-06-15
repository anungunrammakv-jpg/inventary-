import QtQuick
import ".."
import "../atoms"

Item {
    id: root
    anchors.fill: parent
    visible: open
    z: Theme.zPopup

    property bool open: false
    property real menuX: 0
    property real menuY: 0

    readonly property real menuW: 132
    readonly property real rowH: 36

    signal deleteSelected()
    signal tableSearchFocusRequested()

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        hoverEnabled: false
        onClicked: root.hide()
    }

    Item {
        id: panel
        z: 1
        x: root.menuX
        y: root.menuY
        width: col.implicitWidth + 16
        height: col.implicitHeight + 16

        GlassPopupPanel {
            anchors.fill: parent
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        Column {
            id: col
            z: 1
            x: 8
            y: 8
            width: root.menuW
            spacing: 4

            Rectangle {
                width: parent.width
                height: root.rowH
                radius: Theme.radiusSm
                color: delMa.containsMouse ? Qt.rgba(Theme.errColor.r, Theme.errColor.g, Theme.errColor.b, 0.12) : Theme.surfaceHover
                border.width: delMa.containsMouse ? 1 : 0
                border.color: Theme.borderSubtle

                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    verticalAlignment: Text.AlignVCenter
                    text: "🗑 Видалити"
                    color: delMa.containsMouse ? Theme.errColor : Theme.textMain
                    font.pixelSize: Theme.fontPx(0)
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: delMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        root.deleteSelected()
                        root.hide()
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: root.rowH
                radius: Theme.radiusSm
                color: searchMa.containsMouse ? Theme.neonFillHover : Theme.surfaceHover
                border.width: searchMa.containsMouse ? 1 : 0
                border.color: Theme.borderSubtle

                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    verticalAlignment: Text.AlignVCenter
                    text: "🔍 Пошук"
                    color: searchMa.containsMouse ? Theme.primaryButton : Theme.textMain
                    font.pixelSize: Theme.fontPx(0)
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: searchMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        root.tableSearchFocusRequested()
                        root.hide()
                    }
                }
            }
        }
    }

    function hide() {
        open = false
    }

    function show(px, py) {
        var pw = root.menuW + 16
        var minH = root.rowH * 2 + 4 + 16
        var W = parent ? parent.width : 1200
        var H = parent ? parent.height : 800
        menuX = Math.max(8, Math.min(px, W - pw - 8))
        menuY = Math.max(8, Math.min(py, H - minH - 8))
        open = true
        Qt.callLater(function () {
            var pw2 = panel.width
            var ph2 = panel.height
            if (pw2 > 0 && ph2 > 0) {
                menuX = Math.max(8, Math.min(px, W - pw2 - 8))
                menuY = Math.max(8, Math.min(py, H - ph2 - 8))
            }
        })
    }
}
