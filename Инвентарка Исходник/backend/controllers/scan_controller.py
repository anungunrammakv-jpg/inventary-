from PySide6.QtCore import QObject, Signal, Slot

from backend.db_manager import (
    get_all_items,
    get_connection,
    get_scan_history_with_items,
    update_item_cell,
)
from backend.formatting import safe_int
from backend.scanner_logic import process_barcode
from backend.undo_log import (
    UndoLogAdapter,
    pop_undo_entry,
    pop_undo_entry_for_scan,
    push_undo_entry,
)


class ScanController(QObject):
    scanCompleted = Signal(str, str)
    undoCompleted = Signal(bool)
    dataRefreshed = Signal()

    def __init__(self, scan_model, items_model, mode_controller, parent=None):
        super().__init__(parent)
        self._scan_model = scan_model
        self._items_model = items_model
        self._mode_ctrl = mode_controller
        self._undo_log = UndoLogAdapter()

    def get_undo_stack(self):
        """Спільний журнал undo для scan/invoice/db."""
        return self._undo_log

    def _refresh_models(self):
        self._items_model.refresh(get_all_items())
        self._scan_model.refresh(get_scan_history_with_items())

    @Slot(str)
    def processBarcode(self, barcode: str):
        res = process_barcode(
            barcode, self._mode_ctrl.isBoxMode, self._mode_ctrl.isWhMode
        )
        if res.get("status") == "error":
            self.scanCompleted.emit("error", res.get("message", ""))
            return
        push_undo_entry(
            {
                "scan_id": res.get("scan_id"),
                "undo_updates": res.get("undo_updates", []),
            }
        )

        self._scan_model.refresh(get_scan_history_with_items())

        updates = res.get("undo_updates", []) or []
        incremental_ok = True
        for upd in updates:
            i_id = int(upd.get("id", 0))
            delta = int(upd.get("delta", 0))
            if i_id <= 0:
                incremental_ok = False
                break
            ok = self._items_model.applyCounterDelta(i_id, delta)
            if not ok:
                incremental_ok = False
                break
        if not incremental_ok:
            self._items_model.refresh(get_all_items())

        self.scanCompleted.emit("success", "")
        self.dataRefreshed.emit()

    @Slot(result="QVariant")
    def undoLast(self):
        last_action = pop_undo_entry()
        if not last_action:
            self.undoCompleted.emit(False)
            return False
        with get_connection() as conn:
            c = conn.cursor()
            for upd in last_action.get("undo_updates", []):
                i_id, delta = upd["id"], upd["delta"]
                c.execute("SELECT fact, zibrano FROM items WHERE id=?", (i_id,))
                curr = c.fetchone()
                if curr:
                    f_val, z_val = safe_int(curr["fact"]), safe_int(curr["zibrano"])
                    new_z = max(0, z_val - delta)
                    c.execute(
                        "UPDATE items SET zibrano=?, diff=? WHERE id=?",
                        (new_z, new_z - f_val, i_id),
                    )
            scan_id = last_action.get("scan_id")
            if scan_id:
                c.execute("DELETE FROM scan_history WHERE id=?", (scan_id,))
        self._refresh_models()
        self.undoCompleted.emit(True)
        self.dataRefreshed.emit()
        return True

    def _pop_undo_entry_for_scan(self, scan_id: int):
        return pop_undo_entry_for_scan(int(scan_id))

    @staticmethod
    def _apply_undo_updates_cursor(c, undo_updates):
        for upd in undo_updates or []:
            i_id, delta = int(upd["id"]), int(upd["delta"])
            c.execute("SELECT fact, zibrano FROM items WHERE id=?", (i_id,))
            curr = c.fetchone()
            if not curr:
                continue
            f_val, z_val = safe_int(curr["fact"]), safe_int(curr["zibrano"])
            new_z = max(0, z_val - delta)
            c.execute(
                "UPDATE items SET zibrano=?, diff=? WHERE id=?",
                (new_z, new_z - f_val, i_id),
            )

    @Slot("QVariantList")
    def deleteRows(self, row_indices):
        if not row_indices:
            return

        uniq = sorted({int(i) for i in row_indices})
        plans = []
        for idx in uniq:
            row = self._scan_model.get_row_data(idx)
            if not row:
                continue
            sid = row.get("scan_id")
            if sid is None or sid == "":
                continue
            scan_id = int(sid)
            item_id = int(row.get("id", 0) or 0)
            qty = safe_int(row.get("qty", 1))
            plans.append((scan_id, item_id, qty))

        seen_scan = set()
        work = []
        for scan_id, item_id, qty in plans:
            if scan_id in seen_scan:
                continue
            seen_scan.add(scan_id)
            entry = self._pop_undo_entry_for_scan(scan_id)
            work.append((scan_id, item_id, qty, entry))

        with get_connection() as conn:
            c = conn.cursor()
            for scan_id, item_id, qty, entry in work:
                if entry:
                    self._apply_undo_updates_cursor(c, entry.get("undo_updates", []))
                elif item_id > 0:
                    c.execute("SELECT fact, zibrano FROM items WHERE id=?", (item_id,))
                    curr = c.fetchone()
                    if curr:
                        f_val, z_val = safe_int(curr["fact"]), safe_int(curr["zibrano"])
                        new_z = max(0, z_val - qty)
                        c.execute(
                            "UPDATE items SET zibrano=?, diff=? WHERE id=?",
                            (new_z, new_z - f_val, item_id),
                        )
                c.execute("DELETE FROM scan_history WHERE id=?", (scan_id,))

        self._refresh_models()
        self.dataRefreshed.emit()

    @Slot(int, int, str, str)
    def updateScanCell(self, scan_id: int, item_id: int, field: str, new_value: str):
        new_value = str(new_value or "").strip()
        if field not in ("time", "qty"):
            with get_connection() as conn:
                c = conn.cursor()
                update_item_cell(c, item_id, field, new_value)
            self._refresh_models()
            self.dataRefreshed.emit()
            return

        with get_connection() as conn:
            c = conn.cursor()
            if field == "time":
                c.execute("UPDATE scan_history SET time=? WHERE id=?", (new_value, scan_id))
            elif field == "qty":
                new_qty = max(1, safe_int(new_value)) if new_value else 1
                c.execute("SELECT qty FROM scan_history WHERE id=?", (scan_id,))
                old_row = c.fetchone()
                if old_row:
                    old_qty = safe_int(old_row["qty"])
                    if old_qty != new_qty:
                        delta = new_qty - old_qty
                        c.execute("UPDATE scan_history SET qty=? WHERE id=?", (new_qty, scan_id))
                        c.execute("SELECT fact, zibrano FROM items WHERE id=?", (item_id,))
                        curr = c.fetchone()
                        if curr:
                            new_z = max(0, safe_int(curr["zibrano"]) + delta)
                            new_diff = new_z - safe_int(curr["fact"])
                            c.execute(
                                "UPDATE items SET zibrano=?, diff=? WHERE id=?",
                                (new_z, new_diff, item_id),
                            )
        self._refresh_models()
        self.dataRefreshed.emit()
