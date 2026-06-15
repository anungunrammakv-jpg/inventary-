from __future__ import annotations

from typing import Any

from PySide6.QtCore import (
    QAbstractTableModel,
    QByteArray,
    QModelIndex,
    Qt,
    Slot,
)

from backend.formatting import safe_int, status_class_from_diff


class ItemsTableModel(QAbstractTableModel):
    _HEADERS = [
        "Назва",
        "Код ТДБ",
        "Партно",
        "Імей",
        "Штрихкод",
        "Факт 1С",
        "Зібрано",
        "Різниця",
        "Коментар",
    ]
    _KEYS = [
        "name",
        "tdb",
        "partno",
        "imei",
        "barcode",
        "fact",
        "zibrano",
        "diff",
        "comment",
    ]
    _SEARCH_KEYS = (
        "name",
        "tdb",
        "partno",
        "imei",
        "barcode",
        "fact",
        "zibrano",
        "diff",
        "comment",
    )

    def __init__(self, parent=None) -> None:
        super().__init__(parent)
        self._all_rows: list[dict[str, Any]] = []
        self._rows: list[dict[str, Any]] = []
        self._diff_filter: list[str] | None = None

    def rowCount(self, parent: QModelIndex = QModelIndex()) -> int:
        if parent.isValid():
            return 0
        return len(self._rows)

    def columnCount(self, parent: QModelIndex = QModelIndex()) -> int:
        if parent.isValid():
            return 0
        return len(self._KEYS)

    def data(self, index: QModelIndex, role: int = Qt.DisplayRole):
        if not index.isValid():
            return None
        row, col = index.row(), index.column()
        if row < 0 or row >= len(self._rows) or col < 0 or col >= len(self._KEYS):
            return None

        key = self._KEYS[col]
        row_data = self._rows[row]

        if role == Qt.DisplayRole:
            val = row_data.get(key, "")
            return "" if val is None else str(val)
        if role == Qt.UserRole:
            return row_data.get("statusClass", "")
        for i, k in enumerate(self._KEYS):
            if role == Qt.UserRole + 2 + i:
                return row_data.get(k, "")
        return None

    def headerData(self, section: int, orientation: Qt.Orientation, role: int = Qt.DisplayRole):
        if role != Qt.DisplayRole:
            return None
        if orientation == Qt.Horizontal and 0 <= section < len(self._HEADERS):
            return self._HEADERS[section]
        return None

    def roleNames(self) -> dict[int, QByteArray]:
        roles: dict[int, QByteArray] = {
            Qt.DisplayRole: QByteArray(b"display"),
            Qt.UserRole: QByteArray(b"statusClass"),
        }
        for i, key in enumerate(self._KEYS):
            roles[Qt.UserRole + 2 + i] = QByteArray(key.encode("utf-8"))
        return roles

    def _apply_filter(self) -> None:
        if self._diff_filter is None:
            self._rows = list(self._all_rows)
        else:
            allowed = set(self._diff_filter)
            self._rows = [r for r in self._all_rows if str(r.get("diff", "0")) in allowed]

    def _stable_key(self, row: dict[str, Any]) -> str:
        return str(row.get("id", ""))

    def _row_tuple(self, row: dict[str, Any]) -> tuple:
        return tuple(str(row.get(k, "")) for k in self._KEYS) + (str(row.get("statusClass", "")),)

    def _emit_row_changed(self, row_index: int) -> None:
        ncols = len(self._KEYS)
        roles = [Qt.DisplayRole, Qt.UserRole]
        roles.extend(Qt.UserRole + 2 + i for i in range(ncols))
        self.dataChanged.emit(
            self.index(row_index, 0),
            self.index(row_index, ncols - 1),
            roles,
        )

    def _try_incremental_refresh(self, converted: list[dict[str, Any]]) -> bool:
        """Оновити дані без reset, якщо той самий порядок id. Повертає True — reset не потрібен."""
        old = self._all_rows
        if len(old) != len(converted):
            return False
        for i in range(len(old)):
            if self._stable_key(old[i]) != self._stable_key(converted[i]):
                return False
        for i in range(len(old)):
            if self._row_tuple(old[i]) == self._row_tuple(converted[i]):
                continue
            self._all_rows[i] = converted[i]
            self._rows[i] = converted[i]
            self._emit_row_changed(i)
        return True

    @Slot(int, int, result=bool)
    def applyCounterDelta(self, item_id: int, delta: int) -> bool:
        """Update only zibrano/diff (and statusClass) for one item.
        Returns False when filtered mode requires full refresh.
        """
        if self._diff_filter is not None:
            return False

        target_all = -1
        sid = str(item_id)
        for i, row in enumerate(self._all_rows):
            if str(row.get("id", "")) == sid:
                target_all = i
                break
        if target_all < 0:
            return False

        all_row = dict(self._all_rows[target_all])
        z_val = safe_int(all_row.get("zibrano", 0))
        f_val = safe_int(all_row.get("fact", 0))
        new_z = max(0, z_val + safe_int(delta))
        new_d = new_z - f_val
        all_row["zibrano"] = str(new_z)
        all_row["diff"] = str(new_d)
        all_row["statusClass"] = status_class_from_diff(all_row)
        self._all_rows[target_all] = all_row

        target_visible = -1
        for i, row in enumerate(self._rows):
            if str(row.get("id", "")) == sid:
                target_visible = i
                break
        if target_visible < 0:
            return False

        self._rows[target_visible] = dict(all_row)
        ncols = len(self._KEYS)
        roles = [Qt.DisplayRole, Qt.UserRole]
        roles.extend(Qt.UserRole + 2 + i for i in range(ncols))
        self.dataChanged.emit(
            self.index(target_visible, 0),
            self.index(target_visible, ncols - 1),
            roles,
        )
        return True

    @Slot(list)
    def refresh(self, rows: list) -> None:
        converted: list[dict[str, Any]] = []
        for r in rows:
            if not isinstance(r, dict):
                continue
            row = dict(r)
            row["statusClass"] = status_class_from_diff(row)
            converted.append(row)
        if self._diff_filter is None and self._try_incremental_refresh(converted):
            return
        self.beginResetModel()
        self._all_rows = converted
        self._apply_filter()
        self.endResetModel()

    @Slot("QVariantList")
    def applyDiffFilter(self, keys) -> None:
        self.beginResetModel()
        if keys is None:
            self._diff_filter = None
        else:
            self._diff_filter = [str(k) for k in keys]
        self._apply_filter()
        self.endResetModel()

    @Slot()
    def clearDiffFilter(self) -> None:
        self.beginResetModel()
        self._diff_filter = None
        self._apply_filter()
        self.endResetModel()

    @Slot(result="QVariantList")
    def getUniqueDiffValues(self) -> list:
        seen: set[str] = set()
        result: list[dict[str, Any]] = []
        allowed = None if self._diff_filter is None else set(self._diff_filter)
        for r in self._all_rows:
            v = str(r.get("diff", "0"))
            if v not in seen:
                seen.add(v)
                result.append({"key": v, "label": v, "checked": (allowed is None or v in allowed)})
        result.sort(key=lambda x: safe_int(x["key"]))
        return result

    @Slot(int, result="QVariantMap")
    def get_row_data(self, row_index: int) -> dict:
        if row_index < 0 or row_index >= len(self._rows):
            return {}
        return dict(self._rows[row_index])

    @Slot(int, result=str)
    def get_id(self, row_index: int) -> str:
        if row_index < 0 or row_index >= len(self._rows):
            return ""
        v = self._rows[row_index].get("id", "")
        return "" if v is None else str(v)

    @Slot(str, result="QVariantList")
    def findSearchMatches(self, query: str) -> list:
        from backend.search import search_in_rows

        return search_in_rows(self._rows, query, self._SEARCH_KEYS)
