from PySide6.QtCore import QObject, Property, Signal, Slot


class ModeController(QObject):
    modeChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._is_box = False
        self._is_wh = False

    def get_isBoxMode(self):
        return self._is_box

    def get_isWhMode(self):
        return self._is_wh

    isBoxMode = Property(bool, get_isBoxMode, notify=modeChanged)
    isWhMode = Property(bool, get_isWhMode, notify=modeChanged)

    @Slot(bool, bool)
    def setMode(self, is_box: bool, is_wh: bool):
        is_box = bool(is_box)
        is_wh = bool(is_wh)
        # Один активний режим сканування: коробка і склад не разом
        if is_box and is_wh:
            is_wh = False
        if self._is_box == is_box and self._is_wh == is_wh:
            return
        self._is_box = is_box
        self._is_wh = is_wh
        self.modeChanged.emit()
