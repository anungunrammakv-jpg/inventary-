import QtQuick
import ".."

Item {
  id: root
  anchors.fill: parent
  z: Theme.zToast

  property int maxToasts: 4

  Column {
    id: toastColumn
    anchors.right: parent.right; anchors.bottom: parent.bottom
    anchors.rightMargin: 24; anchors.bottomMargin: 24
    spacing: 12
  }

  function show(message, isError) {
    if (toastColumn.children.length >= maxToasts) {
      var oldest = toastColumn.children[0]
      if (oldest && oldest.destroy) oldest.destroy()
    }
    var comp = Qt.createComponent(Qt.resolvedUrl("ToastItem.qml"))
    if (comp.status === Component.Ready) {
      var toast = comp.createObject(toastColumn, { text: message, isError: isError || false })
    }
  }
}
