import QtQuick
import ".."

Item {
    id: root

    property alias text: lbl.text
    property alias color: lbl.color
    property alias font: lbl.font
    property int wrapMode: Text.NoWrap
    property alias horizontalAlignment: lbl.horizontalAlignment
    property alias verticalAlignment: lbl.verticalAlignment
    property alias maximumLineCount: lbl.maximumLineCount
    property alias elide: lbl.elide

    property int padH: 10
    property int padV: 6
    property color plateColor: Theme.surfaceControl
    property color plateBorderColor: Theme.borderSubtle

    /// false — лише текст (прозоро), без підкладки й тіні; для рядків у попапах колонок/фільтра
    property bool showPlate: true

    /// У батька: Layout.fillWidth: true — текст і підкладка на всю ширину (переноси)
    property bool wrapToParent: false

    implicitWidth: wrapToParent ? 1 : lbl.implicitWidth + padH * 2
    implicitHeight: lbl.implicitHeight + padV * 2

    Rectangle {
        id: plate
        z: 0
        anchors.fill: parent
        radius: Theme.radiusSm
        visible: root.showPlate
        color: root.showPlate ? plateColor : "transparent"
        border.width: root.showPlate ? 1 : 0
        border.color: plateBorderColor
        layer.enabled: root.showPlate
        layer.effect: ThemeElevatedShadow {
            tier: "button"
        }
    }

    Text {
        id: lbl
        z: 1
        x: root.padH
        y: root.padV
        width: root.wrapToParent && root.width > root.padH * 2
            ? root.width - root.padH * 2
            : implicitWidth
        wrapMode: (!root.wrapToParent || root.wrapMode !== Text.NoWrap)
            ? root.wrapMode
            : (root.elide !== Text.ElideNone ? Text.NoWrap : Text.WordWrap)
    }
}
