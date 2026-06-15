from PySide6.QtCore import QObject, Signal, Slot

from backend.task_runner import run_background


class ExportController(QObject):
    exportCompleted = Signal(bool, str)

    def __init__(self, invoice_controller, parent=None):
        super().__init__(parent)
        self._invoice_controller = invoice_controller
        self._tasks = []

    def _start_task(self, name, fn, *args):
        task = run_background(name, fn, *args)
        task.signals.finished.connect(self._on_task_finished)
        task.signals.failed.connect(self._on_task_failed)
        self._tasks.append(task)

    @staticmethod
    def _export_excel_job(path: str, invoice_rows: list) -> dict:
        from backend.data_processor import export_to_excel_plain
        from backend.db_manager import get_all_items, get_scan_history_with_items

        path = (path or "").strip().strip('"')
        if not path.lower().endswith(".xlsx"):
            path += ".xlsx"
        items = get_all_items()
        db_list = [
            [
                r["name"],
                r["tdb"],
                r["partno"],
                r["imei"],
                r["barcode"],
                r["fact"],
                r["zibrano"],
                r["diff"],
                r["comment"],
            ]
            for r in items
        ]
        scans = get_scan_history_with_items()
        scan_list = [
            [
                s["time"],
                s["name"],
                s["tdb"],
                s["partno"],
                s.get("imei") or "",
                s["barcode"],
                s["fact"],
                s["qty"],
                s["zibrano"],
                s["diff"],
                s["comment"],
            ]
            for s in scans
        ]
        export_to_excel_plain(path, db_list, scan_list, invoice_rows)
        return {"ok": True, "path": path}

    @Slot(str, object)
    def _on_task_finished(self, name: str, result: object):
        if name != "exportExcel":
            return
        data = result if isinstance(result, dict) else {"ok": False, "path": "Невідомий результат"}
        self.exportCompleted.emit(bool(data.get("ok")), str(data.get("path", "")))

    @Slot(str, str)
    def _on_task_failed(self, name: str, error: str):
        if name == "exportExcel":
            self.exportCompleted.emit(False, error.strip().splitlines()[-1] if error else "Помилка")

    @Slot(str)
    def exportExcel(self, path: str):
        self._start_task("exportExcel", self._export_excel_job, path, list(self._invoice_controller.invoiceData))
