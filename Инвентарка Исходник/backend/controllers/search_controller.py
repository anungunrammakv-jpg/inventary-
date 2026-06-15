from __future__ import annotations

from PySide6.QtCore import QObject, Signal, Slot

from backend.models.items_model import ItemsTableModel
from backend.models.scan_model import ScanTableModel


class SearchController(QObject):
    """Пошук по **видимих** рядках моделі (з урахуванням фільтра diff), індекси = ListView."""

    searchMatchesFound = Signal(list)
    noResults = Signal()

    def __init__(
        self,
        scan_model: ScanTableModel,
        items_model: ItemsTableModel,
        parent: QObject | None = None,
    ) -> None:
        super().__init__(parent)
        self._scan_model = scan_model
        self._items_model = items_model
        self._req_id = 0

    @Slot(str, str)
    def search(self, target: str, query: str) -> None:
        self._req_id += 1
        rid = self._req_id

        q = str(query or "").strip()
        if not q:
            return

        if target == "db":
            matches = self._items_model.findSearchMatches(q)
        elif target == "scan":
            matches = self._scan_model.findSearchMatches(q)
        else:
            if rid == self._req_id:
                self.noResults.emit()
            return

        if rid != self._req_id:
            return
        if not matches:
            self.noResults.emit()
        else:
            self.searchMatchesFound.emit(matches)
