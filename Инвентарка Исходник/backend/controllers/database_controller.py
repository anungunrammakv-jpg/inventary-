from pathlib import Path

from PySide6.QtCore import QObject, Signal, Slot

from backend.task_runner import run_background


class DatabaseController(QObject):
    operationCompleted = Signal(bool, str)
    dataRefreshed = Signal()

    def __init__(self, items_model, scan_model, parent=None):
        super().__init__(parent)
        self._items_model = items_model
        self._scan_model = scan_model
        self._undo_stack_ref = None
        self._tasks = []

    def setUndoStackRef(self, ref):
        self._undo_stack_ref = ref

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
    def _load_database_job(path: str) -> dict:
        from backend.data_processor import load_txt_file, prepare_db_rows
        from backend.db_manager import clear_and_insert_items
        from backend.undo_log import clear_undo_log

        path = (path or "").strip().strip('"')
        if not path or not Path(path).exists():
            return {"ok": False, "msg": "Файл не знайдено", "changed": False}
        table_data = load_txt_file(path)
        prepared = prepare_db_rows(table_data)
        clear_and_insert_items(prepared)
        clear_undo_log()
        return {"ok": True, "msg": f"Завантажено {len(prepared)} рядків", "changed": True}

    @staticmethod
    def _build_file_job(pathObsh: str, pathImei: str, pathSverka: str, outPath: str) -> dict:
        from backend.data_processor import process_data, save_to_txt_and_format, prepare_db_rows
        from backend.db_manager import clear_and_insert_items
        from backend.undo_log import clear_undo_log

        paths = [p.strip().strip('"') for p in [pathObsh, pathImei, pathSverka, outPath]]
        raw_data = process_data(paths[0], paths[1], paths[2])
        table_rows = save_to_txt_and_format(raw_data, paths[3])
        prepared = prepare_db_rows(table_rows)
        clear_and_insert_items(prepared)
        clear_undo_log()
        return {"ok": True, "msg": f"Зібрано {len(prepared)} рядків", "changed": True}

    @staticmethod
    def _clear_all_job() -> dict:
        from backend.db_manager import clear_all_inventory
        from backend.undo_log import clear_undo_log

        clear_all_inventory()
        clear_undo_log()
        return {"ok": True, "msg": "Очищено", "changed": True}

    @Slot(str, object)
    def _on_task_finished(self, name: str, result: object):
        if name not in ("loadDatabase", "buildFile", "clearAll"):
            return
        data = result if isinstance(result, dict) else {"ok": False, "msg": "Невідомий результат", "changed": False}
        ok = bool(data.get("ok"))
        changed = bool(data.get("changed"))
        msg = str(data.get("msg", ""))
        if ok and changed:
            self._refresh_models()
            self.dataRefreshed.emit()
        self.operationCompleted.emit(ok, msg)

    @Slot(str, str)
    def _on_task_failed(self, name: str, error: str):
        if name in ("loadDatabase", "buildFile", "clearAll"):
            self.operationCompleted.emit(False, error.strip().splitlines()[-1] if error else "Помилка")

    @Slot(str)
    def loadDatabase(self, path: str):
        self._start_task("loadDatabase", self._load_database_job, path)

    @Slot(str, str, str, str)
    def buildFile(self, pathObsh: str, pathImei: str, pathSverka: str, outPath: str):
        self._start_task("buildFile", self._build_file_job, pathObsh, pathImei, pathSverka, outPath)

    @Slot()
    def clearAll(self):
        self._start_task("clearAll", self._clear_all_job)

    @Slot("QVariantList")
    def deleteRows(self, row_indices):
        from backend.db_manager import get_connection, get_all_items

        if not row_indices:
            return
        items = get_all_items()
        ids_to_del = [items[int(i)]["id"] for i in row_indices if int(i) < len(items)]
        with get_connection() as conn:
            c = conn.cursor()
            c.executemany("DELETE FROM items WHERE id=?", [(i,) for i in ids_to_del])
        self._refresh_models()
        self.dataRefreshed.emit()

    @Slot(int, str, str)
    def updateDbCell(self, item_id: int, field: str, new_value: str):
        from backend.db_manager import get_connection, update_item_cell

        new_value = str(new_value or "").strip()
        with get_connection() as conn:
            c = conn.cursor()
            update_item_cell(c, item_id, field, new_value)
        self._refresh_models()
        self.dataRefreshed.emit()
