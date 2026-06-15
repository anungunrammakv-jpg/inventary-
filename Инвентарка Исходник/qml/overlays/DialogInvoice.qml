import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../atoms"

Popup {
    id: root
    modal: true
    anchors.centerIn: parent
    width: 720
    padding: 32

    signal pasteRequested(string barcodes, string quantities)
    signal fileImportRequested(string path)
    signal pickFileRequested()

    background: GlassPopupPanel {}

    contentItem: ColumnLayout {
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            PopupBackedText {
                text: "📄 Накладна"
                color: Theme.textBright
                font.pixelSize: Theme.fontPx(5)
                font.weight: Font.Bold
            }
            Item {
                Layout.fillWidth: true
            }
            ClayButton {
                text: "✕"
                padding: 4
                leftPadding: 10
                rightPadding: 10
                onClicked: root.close()
            }
        }

        PopupBackedText {
            Layout.fillWidth: true
            wrapToParent: true
            text: "Ручний ввід: вставте списки стовпцями (кількість необов'язкова, порожньо = 1)."
            color: Theme.textMuted
            font.pixelSize: Theme.fontPx(-1)
            wrapMode: Text.Wrap
        }

        RowLayout {
            spacing: 16
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 8
                Layout.fillWidth: true
                PopupBackedText {
                    text: "Штрихкоди / коди"
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontPx(-1)
                    font.weight: Font.DemiBold
                }
                ScrollView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 220
                    TextArea {
                        id: barcodesArea
                        color: Theme.textBright
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontPx(0)
                        placeholderText: "Кожен рядок — окремий код"
                        placeholderTextColor: Theme.textMuted
                        background: TextAreaInputSurface {}
                    }
                }
            }
            ColumnLayout {
                spacing: 8
                Layout.fillWidth: true
                PopupBackedText {
                    text: "Кількість"
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontPx(-1)
                    font.weight: Font.DemiBold
                }
                ScrollView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 220
                    TextArea {
                        id: qtyArea
                        color: Theme.textBright
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontPx(0)
                        placeholderText: "Порожньо = 1 за рядком"
                        placeholderTextColor: Theme.textMuted
                        background: TextAreaInputSurface {}
                    }
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignRight
            ClayButton {
                text: "Застосувати список"
                primary: true
                onClicked: {
                    pasteRequested(barcodesArea.text, qtyArea.text)
                    root.close()
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.borderSubtle
            Layout.topMargin: 6
            Layout.bottomMargin: 2
        }

        PopupBackedText {
            Layout.fillWidth: true
            wrapToParent: true
            text: "Або імпорт накладної з файлу Excel (як раніше)."
            color: Theme.textMuted
            font.pixelSize: Theme.fontPx(-1)
            wrapMode: Text.Wrap
        }

        RowLayout {
            spacing: 16
            PopupBackedText {
                text: "Файл:"
                color: Theme.textMuted
                font.pixelSize: Theme.fontPx(0)
                font.weight: Font.DemiBold
                Layout.alignment: Qt.AlignVCenter
            }
            ClayInput {
                id: invPathInput
                readOnly: true
                Layout.fillWidth: true
            }
            ClayButton {
                text: "📂"
                onClicked: pickFileRequested()
            }
        }

        RowLayout {
            spacing: 10
            Layout.alignment: Qt.AlignRight
            Layout.topMargin: 12
            ClayButton {
                text: "Скасувати"
                onClicked: root.close()
            }
            ClayButton {
                text: "Імпортувати з файлу"
                primary: true
                enabled: invPathInput.text.trim().length > 0
                onClicked: {
                    if (invPathInput.text.trim().length === 0)
                        return
                    fileImportRequested(invPathInput.text)
                    root.close()
                }
            }
        }
    }

    function setFilePath(path) {
        invPathInput.text = path
    }
}
