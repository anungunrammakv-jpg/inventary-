import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../atoms"

Popup {
    id: root
    modal: true
    anchors.centerIn: parent
    width: 500
    padding: 32

    property alias pathObsh: obshRow.pathText
    property alias pathImei: imeiRow.pathText
    property alias pathSverka: sverkaRow.pathText

    signal buildRequested(string pathObsh, string pathImei, string pathSverka)
    signal pickFileRequested(string fieldName)

    background: GlassPopupPanel {}

    contentItem: ColumnLayout {
        spacing: 16

        PopupBackedText {
            Layout.fillWidth: true
            text: "⚙️ Зібрати файл"
            color: Theme.textBright
            font.pixelSize: Theme.fontPx(5)
            font.weight: Font.Bold
        }

        BuildFileRow {
            id: obshRow
            caption: "ОБЩ:"
            onBrowse: pickFileRequested("obsh")
        }
        BuildFileRow {
            id: imeiRow
            caption: "ІМЕЙ:"
            onBrowse: pickFileRequested("imei")
        }
        BuildFileRow {
            id: sverkaRow
            caption: "СВЕРКА:"
            onBrowse: pickFileRequested("sverka")
        }

        RowLayout {
            spacing: 10
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignRight
            Layout.topMargin: 12
            ClayButton {
                text: "Скасувати"
                onClicked: root.close()
            }
            ClayButton {
                text: "Пуск"
                primary: true
                onClicked: {
                    buildRequested(pathObsh, pathImei, pathSverka)
                    root.close()
                }
            }
        }
    }
}
