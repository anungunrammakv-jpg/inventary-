#!/usr/bin/env python3
import sys
import os
import io
import logging
from pathlib import Path


def _is_frozen() -> bool:
    return bool(getattr(sys, "frozen", False)) and bool(getattr(sys, "_MEIPASS", None))


def _app_base() -> Path:
    if _is_frozen():
        return Path(sys._MEIPASS)
    return Path(__file__).resolve().parent


def _run_lan_api_server() -> None:
    base = _app_base()
    os.chdir(base)
    bp = str(base)
    if bp not in sys.path:
        sys.path.insert(0, bp)
    from server_main import main as _srv_main

    _srv_main()


if __name__ == "__main__" and "--run-lan-server" in sys.argv:
    _run_lan_api_server()
    raise SystemExit(0)

if sys.platform == "win32":
    try:
        sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
        sys.stderr = io.TextIOWrapper(sys.stderr.buffer, encoding="utf-8")
    except Exception:
        pass

os.environ["QT_QUICK_CONTROLS_STYLE"] = "Basic"

SCRIPT_DIR = _app_base()
os.chdir(SCRIPT_DIR)

if _is_frozen():
    _log_dir = Path(os.environ.get("LOCALAPPDATA", str(Path.home() / "AppData" / "Local"))) / "KvShop_Inventory"
    _log_dir.mkdir(parents=True, exist_ok=True)
    LOG_FILE = _log_dir / "kvshop_inventory.log"
else:
    LOG_FILE = SCRIPT_DIR / "kvshop_inventory.log"

_log_handlers = [logging.FileHandler(LOG_FILE, encoding="utf-8")]
if not _is_frozen():
    _log_handlers.append(logging.StreamHandler(sys.stdout))

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
    handlers=_log_handlers,
)
log = logging.getLogger("KvShopInventory")
log.info("=== Запуск KvShop Inventory ===")

from PySide6.QtWidgets import QApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtGui import QFontDatabase
from backend.models.items_model import ItemsTableModel
from backend.models.scan_model import ScanTableModel

from backend.controllers.mode_controller import ModeController
from backend.controllers.scan_controller import ScanController
from backend.controllers.database_controller import DatabaseController
from backend.controllers.invoice_controller import InvoiceController
from backend.controllers.export_controller import ExportController
from backend.controllers.search_controller import SearchController
from backend.controllers.settings_controller import SettingsController
from backend.controllers.server_host_controller import ServerHostController

_qt_argv = [a for a in sys.argv if a != "--run-lan-server"]
app = QApplication(_qt_argv)
app.setApplicationName("KvShop Inventory")
app.setOrganizationName("KvShop")

for font_file in (SCRIPT_DIR / "resources" / "fonts").glob("*.ttf"):
    QFontDatabase.addApplicationFont(str(font_file))

items_model = ItemsTableModel()
scan_model = ScanTableModel()

mode_ctrl = ModeController()
scan_ctrl = ScanController(scan_model, items_model, mode_ctrl)
db_ctrl = DatabaseController(items_model, scan_model)
invoice_ctrl = InvoiceController(scan_model, items_model)
export_ctrl = ExportController(invoice_ctrl)
search_ctrl = SearchController(scan_model, items_model)
settings_ctrl = SettingsController()
server_host = ServerHostController(items_model, scan_model, settings_ctrl)

invoice_ctrl.setUndoStack(scan_ctrl.get_undo_stack())
db_ctrl.setUndoStackRef(scan_ctrl.get_undo_stack())

scan_ctrl.dataRefreshed.connect(server_host.notifyLanClientsDataChanged)
db_ctrl.dataRefreshed.connect(server_host.notifyLanClientsDataChanged)
invoice_ctrl.dataRefreshed.connect(server_host.notifyLanClientsDataChanged)

engine = QQmlApplicationEngine()

ctx = engine.rootContext()
ctx.setContextProperty("scanModel", scan_model)
ctx.setContextProperty("dbModel", items_model)
ctx.setContextProperty("scanCtrl", scan_ctrl)
ctx.setContextProperty("dbCtrl", db_ctrl)
ctx.setContextProperty("invoiceCtrl", invoice_ctrl)
ctx.setContextProperty("exportCtrl", export_ctrl)
ctx.setContextProperty("searchCtrl", search_ctrl)
ctx.setContextProperty("modeCtrl", mode_ctrl)
ctx.setContextProperty("settingsCtrl", settings_ctrl)
ctx.setContextProperty("serverHost", server_host)

qml_dir = str(SCRIPT_DIR / "qml")
engine.addImportPath(qml_dir)
engine.load(os.path.join(qml_dir, "Main.qml"))

if not engine.rootObjects():
    log.error("Не вдалося завантажити QML")
    sys.exit(1)

from backend.db_manager import get_all_items, get_scan_history_with_items

items_model.refresh(get_all_items())
scan_model.refresh(get_scan_history_with_items())

app.aboutToQuit.connect(server_host.stopServer)

sys.exit(app.exec())
