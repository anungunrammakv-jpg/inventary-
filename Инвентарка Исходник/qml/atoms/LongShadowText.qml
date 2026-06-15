import QtQuick
import ".."

/// Наслідування CSS long-shadow: кілька зміщених копій тексту з градієнтом кольору (як у Compass mixin).
Item {
    id: root

    property alias text: mainText.text
    property bool hovered: false
    property color frontColor: Theme.textMuted
    property color frontColorHover: Theme.textMain
    /// Колір «далекого» кінця тіні ≈ фон плашки
    property color shadowLight: "#d6f0df"
    /// Темний початок тіні (як darken(bg, 30%))
    property color shadowDark: Qt.darker(shadowLight, 2.9)
    /// Кількість шарів тіні (менше + менший крок = коротша тінь)
    property int steps: 6
    /// Фіксований розмір шрифта — не з Theme.baseFontSize / налаштувань
    property int fontPixelSize: 20
    property int fontWeight: Font.Normal
    property string fontFamily: Theme.fontUI
    property int horizontalAlignment: Text.AlignHCenter
    property int verticalAlignment: Text.AlignVCenter
    property int elideMode: Text.ElideRight
    /// Міжлітерний інтервал (px) для всіх шарів
    property real letterSpacing: 0
    /// Зміщення кожного кроку тіні (1 = як раніше; >1 — довша тінь)
    property real shadowOffsetPerStep: 1

    readonly property color _front: hovered ? frontColorHover : frontColor

    Repeater {
        model: root.steps
        Text {
            required property int index
            property int step: index + 1
            property real tt: root.steps <= 1 ? 0 : (step - 1) / (root.steps - 1)
            property color shade: Qt.rgba(
                root.shadowDark.r + (root.shadowLight.r - root.shadowDark.r) * tt,
                root.shadowDark.g + (root.shadowLight.g - root.shadowDark.g) * tt,
                root.shadowDark.b + (root.shadowLight.b - root.shadowDark.b) * tt,
                0.58 - 0.46 * tt
            )
            z: root.steps - step
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: step * root.shadowOffsetPerStep
            anchors.verticalCenterOffset: step * root.shadowOffsetPerStep
            width: parent.width
            height: parent.height
            text: root.text
            color: shade
            font.pixelSize: root.fontPixelSize
            font.weight: root.fontWeight
            font.family: root.fontFamily
            font.letterSpacing: root.letterSpacing
            horizontalAlignment: root.horizontalAlignment
            verticalAlignment: root.verticalAlignment
            elide: root.elideMode
            clip: true
        }
    }

    Text {
        id: mainText
        z: 10000
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
        color: root._front
        font.pixelSize: root.fontPixelSize
        font.weight: root.fontWeight
        font.family: root.fontFamily
        font.letterSpacing: root.letterSpacing
        horizontalAlignment: root.horizontalAlignment
        verticalAlignment: root.verticalAlignment
        elide: root.elideMode
        clip: true
        Behavior on color {
            ColorAnimation {
                duration: 90
                easing.type: Easing.OutCubic
            }
        }
    }
}
