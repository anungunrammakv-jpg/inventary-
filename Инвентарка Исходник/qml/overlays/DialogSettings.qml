import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import ".."
import "../atoms"

Popup {
    id: root
    modal: true
    anchors.centerIn: parent
    width: Math.min(520, ApplicationWindow.window ? ApplicationWindow.window.width - 48 : 520)
    height: ApplicationWindow.window
        ? Math.min(520, ApplicationWindow.window.height * 0.88)
        : 520
    padding: 24
    closePolicy: Popup.CloseOnPressOutside | Popup.CloseOnEscape

    readonly property real _fontPx: Theme.baseFontSize

    onOpened: _pullFromTheme()
    onClosed: Theme.saveToSettings()

    background: GlassPopupPanel {}

    contentItem: ColumnLayout {
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            PopupBackedText {
                text: "Налаштування теми"
                color: Theme.textBright
                font.pixelSize: _fontPx + 4
                font.weight: Font.Bold
            }
            Item {
                Layout.fillWidth: true
            }
            ClayButton {
                text: "✖"
                padding: 4
                leftPadding: 10
                rightPadding: 10
                onClicked: root.close()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.borderSubtle
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            ColumnLayout {
                width: root.width - root.leftPadding - root.rightPadding
                spacing: 20

                // —— Кольори та підсвітка ——
                PopupBackedText {
                    text: "Кольори та підсвітка"
                    color: Theme.textMuted
                    font.pixelSize: _fontPx - 1
                    font.weight: Font.DemiBold
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    Label {
                        text: "Колір акценту"
                        color: Theme.textMain
                        font.pixelSize: _fontPx
                        Layout.alignment: Qt.AlignTop
                        Layout.topMargin: 8
                        Layout.preferredWidth: 152
                    }
                    ColorPaletteButton {
                        previewColor: Theme.accentColor
                        onColorChosen: function (c) {
                            Theme.accentColor = c
                            Theme.saveToSettings()
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: "Сила тіні під елементами"
                        color: Theme.textMain
                        font.pixelSize: _fontPx
                        Layout.preferredWidth: 152
                        Layout.alignment: Qt.AlignVCenter
                    }
                    ValueSlider {
                        id: glowSlider
                        from: 0.15
                        to: 2.5
                        stepSize: 0.05
                        Layout.fillWidth: true
                        onMoved: {
                            Theme.neonGlowIntensity = value
                            Theme.saveToSettings()
                        }
                    }
                    Label {
                        text: glowSlider.value.toFixed(2) + "×"
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontPx(-1)
                        Layout.preferredWidth: 44
                    }
                }

                PopupBackedText {
                    Layout.fillWidth: true
                    wrapToParent: true
                    text: "Множник прозорості тіні (кнопки, поля вводу, плашки хедера тощо). Рамки та заливки при наведенні не змінюються."
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontPx(-1)
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    Label {
                        text: "Колір тіней"
                        color: Theme.textMain
                        font.pixelSize: _fontPx
                        Layout.alignment: Qt.AlignTop
                        Layout.topMargin: 8
                        Layout.preferredWidth: 152
                    }
                    ColorPaletteButton {
                        previewColor: Theme.elevShadowColor
                        onColorChosen: function (c) {
                            Theme.elevShadowColor = c
                            Theme.saveToSettings()
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.borderSubtle
                }

                // —— Текст ——
                PopupBackedText {
                    text: "Текст"
                    color: Theme.textMuted
                    font.pixelSize: _fontPx - 1
                    font.weight: Font.DemiBold
                }

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: "Розмір шрифта"
                        color: Theme.textMain
                        font.pixelSize: _fontPx
                        Layout.preferredWidth: 152
                    }
                    ValueSlider {
                        id: fontSlider
                        from: 10
                        to: 20
                        stepSize: 1
                        Layout.fillWidth: true
                        onMoved: {
                            Theme.baseFontSize = value
                            Theme.saveToSettings()
                        }
                    }
                    Label {
                        text: fontSlider.value + "px"
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontPx(-1)
                        Layout.preferredWidth: 44
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.borderSubtle
                }

                // —— Тло хедера: написи режиму (фон, під кнопками) ——
                PopupBackedText {
                    text: "Фон хедера (режим)"
                    color: Theme.textMuted
                    font.pixelSize: _fontPx - 1
                    font.weight: Font.DemiBold
                }

                PopupBackedText {
                    Layout.fillWidth: true
                    wrapToParent: true
                    text: "Кількість «копій» назви активного режиму в випадкових місцях панелі (рівний текст, шар під кнопками)."
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontPx(-1)
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: "Кількість написів"
                        color: Theme.textMain
                        font.pixelSize: _fontPx
                        Layout.preferredWidth: 152
                    }
                    ValueSlider {
                        id: wmCountSlider
                        from: 1
                        to: 24
                        stepSize: 1
                        Layout.fillWidth: true
                        onMoved: {
                            Theme.modeWatermarkCount = Math.round(value)
                            Theme.saveToSettings()
                        }
                    }
                    Label {
                        text: Math.round(wmCountSlider.value)
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontPx(-1)
                        Layout.preferredWidth: 44
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: "Зерно випадку"
                        color: Theme.textMain
                        font.pixelSize: _fontPx
                        Layout.preferredWidth: 152
                    }
                    ValueSlider {
                        id: wmSeedSlider
                        from: 0
                        to: 9999
                        stepSize: 1
                        Layout.fillWidth: true
                        onMoved: {
                            Theme.modeWatermarkSeed = Math.round(value)
                            Theme.saveToSettings()
                        }
                    }
                    Label {
                        text: Math.round(wmSeedSlider.value)
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontPx(-1)
                        Layout.preferredWidth: 44
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.borderSubtle
                }

                // —— Тло вікна ——
                PopupBackedText {
                    text: "Тло вікна"
                    color: Theme.textMuted
                    font.pixelSize: _fontPx - 1
                    font.weight: Font.DemiBold
                }

                PopupBackedText {
                    Layout.fillWidth: true
                    wrapToParent: true
                    text: Theme.bgImagePath ? Theme.bgImagePath : "— без зображення"
                    color: Theme.textMuted
                    font.pixelSize: _fontPx - 1
                    wrapMode: Text.WrapAnywhere
                    maximumLineCount: 2
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    ClayButton {
                        text: "Обрати зображення…"
                        onClicked: bgImageFileDialog.open()
                    }
                    ClayButton {
                        text: "Прибрати"
                        onClicked: {
                            Theme.bgImagePath = ""
                            Theme.saveToSettings()
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: "Затемнення тла"
                        color: Theme.textMain
                        font.pixelSize: _fontPx
                        Layout.preferredWidth: 152
                    }
                    ValueSlider {
                        id: bgOverlaySlider
                        from: 0.0
                        to: 0.92
                        stepSize: 0.02
                        Layout.fillWidth: true
                        onMoved: {
                            Theme.bgImageOverlayOpacity = value
                            Theme.saveToSettings()
                        }
                    }
                    Label {
                        text: (bgOverlaySlider.value * 100).toFixed(0) + "%"
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontPx(-1)
                        Layout.preferredWidth: 40
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.borderSubtle
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Layout.preferredHeight: 44

            ClayButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "Скинути за замовчуванням"
                danger: true
                onClicked: {
                    Theme.resetDefaults()
                    _pullFromTheme()
                }
            }
            ClayButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "Готово"
                primary: true
                onClicked: {
                    Theme.saveToSettings()
                    root.close()
                }
            }
        }
    }

    FileDialog {
        id: bgImageFileDialog
        title: "Оберіть зображення тла"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp)", "All files (*)"]
        fileMode: FileDialog.OpenFile
        onAccepted: {
            var path = selectedFile.toString().replace("file:///", "")
            try {
                path = decodeURIComponent(path)
            } catch (e) {}
            Theme.bgImagePath = path
            Theme.saveToSettings()
        }
    }

    function _pullFromTheme() {
        fontSlider.value = Theme.baseFontSize
        bgOverlaySlider.value = Theme.bgImageOverlayOpacity
        glowSlider.value = Theme.neonGlowIntensity
        wmCountSlider.value = Theme.modeWatermarkCount
        wmSeedSlider.value = Theme.modeWatermarkSeed
    }
}
