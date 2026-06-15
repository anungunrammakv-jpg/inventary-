import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../atoms"

/// Підтвердження очищення бази — той самий стиль, що й інші попапи (GlassPopupPanel + ClayButton).
Popup {
    id: root

    modal: true
    dim: true
    padding: 0
    width: Math.min(440, ApplicationWindow.window ? ApplicationWindow.window.width - 48 : 440)
    anchors.centerIn: parent
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    signal confirmed()

    background: GlassPopupPanel {}

    contentItem: ColumnLayout {
        spacing: 0
        width: parent.width

        ColumnLayout {
            Layout.fillWidth: true
            Layout.margins: 24
            spacing: 14

            PopupBackedText {
                text: "Очистити базу?"
                color: Theme.textBright
                font.pixelSize: Theme.fontPx(2)
                font.weight: Font.Bold
            }

            PopupBackedText {
                Layout.fillWidth: true
                wrapToParent: true
                text: "Буде повністю видалено все з бази: товари та історія сканів. Цю дію не скасувати."
                color: Theme.textMain
                font.pixelSize: Theme.fontPx(0)
                wrapMode: Text.Wrap
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.borderSubtle
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 20
            spacing: 12

            ClayButton {
                Layout.fillWidth: true
                text: "Скасувати"
                onClicked: root.close()
            }

            ClayButton {
                Layout.fillWidth: true
                text: "Очистити все"
                danger: true
                onClicked: {
                    root.close()
                    root.confirmed()
                }
            }
        }
    }
}
