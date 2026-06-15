from PySide6.QtCore import QObject, QSettings, Slot

class SettingsController(QObject):
    def __init__(self, parent=None):
        super().__init__(parent)
        self._settings = QSettings("KvShop", "KvShop Inventory")

    @Slot(str, "QVariant")
    def save(self, key: str, value):
        self._settings.setValue(key, value)

    @Slot(str, "QVariant", result="QVariant")
    def load(self, key: str, default_value=None):
        return self._settings.value(key, default_value)

    @Slot(str)
    def remove(self, key: str):
        self._settings.remove(key)
