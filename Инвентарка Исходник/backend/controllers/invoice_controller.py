import threading

from PySide6.QtCore import QObject, Property, Signal, Slot

from backend.task_runner import run_background


class InvoiceController(QObject):
    importCompleted = Signal(bool, str)
    dataRefreshed = Signal()
    invoiceDataChanged = Signal()

    def __init__(self, scan_model, items_model, parent=None):
        super().__init__(parent)
        self._scan_model = scan_model
        self._items_model = items_model
        self._undo_stack = []
        self._invoice_data = []
        self._state_lock = threading.Lock()
        self._tasks = []

    def setUndoStack(self, stack):
        if stack is not None:
            self._undo_stack = stack

    def get_invoiceData(self):
        return self._invoice_data

    invoiceData = Property(list, get_invoiceData, notify=invoiceDataChanged)

    def _refresh_models(self):
        from backend.db_manager import get_all_items, get_scan_history_with_items

        self._items_model.refresh(get_all_items())
        self._scan_model.refresh(get_scan_history_with_items())

    def _start_task(self, name, fn, *args):
        task = run_background(name, fn, *args)
        task.signals.finished.connect(self._on_task_finished)
        task.signals.failed.connect(self._on_task_failed)
        self._tasks.append(task)

    @staticmethod
    def _import_file_job(path: str, invoice_data: list) -> dict:
        from backend.logic_invoice import process_invoice_file
        from backend.undo_log import UndoLogAdapter

        data = list(invoice_data or [])
        lock = threading.Lock()
        ok, msg = process_invoice_file(path, UndoLogAdapter(), data, lock)
        return {"ok": bool(ok), "msg": msg, "invoice_data": data, "changed": bool(ok)}

    @staticmethod
    def _apply_pasted_job(rows) -> dict:
        from backend.formatting import safe_int
        from backend.scanner_logic import process_invoice_row
        from backend.undo_log import push_undo_entry

        count = 0
        for r in rows or []:
            if isinstance(r, dict):
                ident = str(r.get("ident") or r.get("barcode") or "").strip()
                qty = r.get("qty", 1)
            elif isinstance(r, (list, tuple)) and len(r) >= 1:
                ident = str(r[0] or "").strip()
                qty = r[1] if len(r) > 1 else 1
            else:
                continue
            if not ident:
                continue
            q = max(1, safe_int(qty))
            res = process_invoice_row(ident, q)
            if res.get("status") == "error":
                continue
            push_undo_entry(
                {
                    "scan_id": res.get("scan_id"),
                    "undo_updates": res.get("undo_updates", []),
                }
            )
            count += 1
        return {"ok": True, "msg": f"+{count} записів", "changed": True}

    @Slot(str, object)
    def _on_task_finished(self, name: str, result: object):
        if name not in ("importFromFile", "applyPastedBarcodes"):
            return
        data = result if isinstance(result, dict) else {"ok": False, "msg": "Невідомий результат", "changed": False}
        ok = bool(data.get("ok"))
        if name == "importFromFile":
            self._invoice_data = list(data.get("invoice_data") or self._invoice_data)
            self.invoiceDataChanged.emit()
        if bool(data.get("changed")):
            self._refresh_models()
            self.dataRefreshed.emit()
        self.importCompleted.emit(ok, str(data.get("msg", "")))

    @Slot(str, str)
    def _on_task_failed(self, name: str, error: str):
        if name in ("importFromFile", "applyPastedBarcodes"):
            self.importCompleted.emit(False, error.strip().splitlines()[-1] if error else "Помилка")

    @Slot(str)
    def importFromFile(self, path: str):
        self._start_task("importFromFile", self._import_file_job, path, list(self._invoice_data))

    @Slot("QVariantList")
    def applyPastedBarcodes(self, rows):
        self._start_task("applyPastedBarcodes", self._apply_pasted_job, rows)
