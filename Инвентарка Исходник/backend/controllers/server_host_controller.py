from __future__ import annotations

import json
import logging
import sys
import socket
import threading
import urllib.error
import urllib.request
import uuid
from pathlib import Path

log = logging.getLogger(__name__)

from PySide6.QtCore import QObject, Property, QProcess, QProcessEnvironment, QTimer, QUrl, Signal, Slot
from PySide6.QtGui import QGuiApplication
from PySide6.QtNetwork import QAbstractSocket
from PySide6.QtWebSockets import QWebSocket

from backend.db_manager import get_all_items, get_scan_history_with_items

# Фіксований порт LAN API (HTTP/WS). Один порт — простіше правило брандмауера.
LAN_HTTP_PORT = 8787


def _project_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _local_ipv4() -> str:
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.settimeout(0.3)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except OSError:
        return "127.0.0.1"


class ServerHostController(QObject):
    serverStateChanged = Signal()
    modelsRefreshed = Signal()
    logLine = Signal(str)

    def __init__(self, items_model, scan_model, settings_ctrl, parent=None):
        super().__init__(parent)
        self._items = items_model
        self._scan = scan_model
        self._settings = settings_ctrl
        self._proc = QProcess(self)
        self._ws = QWebSocket()
        self._root = _project_root()
        self._server_script = self._root / "server_main.py"
        self._poll_timer = QTimer(self)
        self._poll_timer.setInterval(3500)
        self._poll_timer.timeout.connect(self._poll_refresh_if_running)
        self._ws_open_timer = QTimer(self)
        self._ws_open_timer.setSingleShot(True)
        self._ws_open_timer.timeout.connect(self._connect_websocket)

        self._proc.finished.connect(self._on_process_finished)
        self._proc.readyReadStandardOutput.connect(self._read_stdout)
        self._proc.readyReadStandardError.connect(self._read_stderr)
        self._ws.textMessageReceived.connect(self._on_ws_message)
        self._ws.connected.connect(self._on_ws_connected)
        self._ws.disconnected.connect(self._on_ws_disconnected)

        self._listen_url_qr_cache: str = ""
        self._listen_url_qr_key: str = ""

        tok = self._settings.load("network/apiToken", "")
        if not tok or not str(tok).strip():
            tok = uuid.uuid4().hex
            self._settings.save("network/apiToken", tok)

        self.serverStateChanged.emit()

    def _read_stdout(self) -> None:
        data = bytes(self._proc.readAllStandardOutput()).decode("utf-8", errors="replace")
        if data.strip():
            self.logLine.emit(data.strip())

    def _read_stderr(self) -> None:
        data = bytes(self._proc.readAllStandardError()).decode("utf-8", errors="replace")
        if data.strip():
            self.logLine.emit(data.strip())

    def _on_process_finished(self) -> None:
        self._poll_timer.stop()
        self._ws.abort()
        self.serverStateChanged.emit()

    def _on_ws_disconnected(self) -> None:
        self.serverStateChanged.emit()

    def _on_ws_message(self, message: str) -> None:
        try:
            msg = json.loads(message)
            if msg.get("type") == "data_changed":
                self.refreshModelsFromDb()
        except json.JSONDecodeError:
            if "data_changed" in message:
                self.refreshModelsFromDb()

    def _on_ws_connected(self) -> None:
        token = str(self._settings.load("network/apiToken", "") or "")
        self._ws.sendTextMessage(json.dumps({"type": "auth", "token": token}))

    def _connect_websocket(self) -> None:
        if not self.serverRunning:
            return
        url = QUrl(f"ws://127.0.0.1:{LAN_HTTP_PORT}/ws")
        if self._ws.state() == QAbstractSocket.SocketState.ConnectedState:
            return
        self._ws.open(url)

    def _poll_refresh_if_running(self) -> None:
        if not self.serverRunning:
            return
        if self._ws.state() == QAbstractSocket.SocketState.ConnectedState:
            return
        self.refreshModelsFromDb()

    @Property(bool, notify=serverStateChanged)
    def serverRunning(self) -> bool:
        return self._proc.state() != QProcess.ProcessState.NotRunning

    @Property(str, constant=False, notify=serverStateChanged)
    def listenUrl(self) -> str:
        return f"http://{_local_ipv4()}:{LAN_HTTP_PORT}/"

    def _listen_url_qr_data_url(self) -> str:
        url = self.listenUrl
        if self._listen_url_qr_key == url and self._listen_url_qr_cache:
            return self._listen_url_qr_cache
        self._listen_url_qr_key = url
        self._listen_url_qr_cache = ""
        try:
            import base64
            from io import BytesIO

            import segno

            q = segno.make(url.strip(), error="m")
            buf = BytesIO()
            q.save(buf, kind="png", scale=5, dark="#2a2c33", light="#faf9f5")
            b64 = base64.standard_b64encode(buf.getvalue()).decode("ascii")
            self._listen_url_qr_cache = f"data:image/png;base64,{b64}"
        except Exception as e:
            log.warning("Не вдалося згенерувати QR для %s: %s — встановіть segno: pip install segno", url, e)
        return self._listen_url_qr_cache

    @Property(str, constant=False, notify=serverStateChanged)
    def listenUrlQrDataUrl(self) -> str:
        return self._listen_url_qr_data_url()

    @Property(str, constant=False, notify=serverStateChanged)
    def apiToken(self) -> str:
        return str(self._settings.load("network/apiToken", "") or "")

    @Slot()
    def generateLanPassword(self) -> None:
        p = uuid.uuid4().hex
        self._settings.save("network/apiToken", p)
        self.serverStateChanged.emit()

    @Slot(str)
    def saveLanPassword(self, pwd: str) -> None:
        p = (pwd or "").strip()
        if not p:
            return
        self._settings.save("network/apiToken", p)
        self.serverStateChanged.emit()

    @Slot()
    def copyListenUrlToClipboard(self) -> None:
        QGuiApplication.clipboard().setText(self.listenUrl)

    @Slot()
    def copyApiTokenToClipboard(self) -> None:
        QGuiApplication.clipboard().setText(self.apiToken)

    @Slot(str)
    def copyTextToClipboard(self, text: str) -> None:
        QGuiApplication.clipboard().setText(text or "")

    @Slot()
    def refreshModelsFromDb(self) -> None:
        try:
            self._items.refresh(get_all_items())
            self._scan.refresh(get_scan_history_with_items())
            self.modelsRefreshed.emit()
        except Exception:
            pass

    @Slot()
    def notifyLanClientsDataChanged(self) -> None:
        """Після змін БД з десктопу — сповістити всіх WS-клієнтів через API-процес."""
        if not self.serverRunning:
            return
        token = str(self._settings.load("network/apiToken", "") or "").strip()
        if not token:
            return
        url = f"http://127.0.0.1:{LAN_HTTP_PORT}/api/notify/data-changed"
        headers = {"Authorization": f"Bearer {token}", "Content-Type": "application/json"}

        def _post() -> None:
            try:
                req = urllib.request.Request(url, data=b"{}", headers=headers, method="POST")
                with urllib.request.urlopen(req, timeout=3.0) as resp:
                    if resp.status != 200:
                        log.debug("notify data-changed HTTP %s", resp.status)
            except (urllib.error.URLError, OSError, TimeoutError) as e:
                log.debug("notify data-changed failed: %s", e)

        threading.Thread(target=_post, daemon=True).start()

    @Slot()
    def startServer(self) -> None:
        if self.serverRunning:
            return
        frozen = bool(getattr(sys, "frozen", False))
        if not frozen and not self._server_script.is_file():
            self.logLine.emit("Не знайдено server_main.py")
            return
        token = str(self._settings.load("network/apiToken", "") or "").strip()
        if not token:
            token = uuid.uuid4().hex
            self._settings.save("network/apiToken", token)

        env = QProcessEnvironment.systemEnvironment()
        env.insert("KVSHOP_API_TOKEN", token)
        env.insert("KVSHOP_API_PORT", str(LAN_HTTP_PORT))
        self._proc.setProcessEnvironment(env)
        self._proc.setWorkingDirectory(str(self._root))
        if frozen:
            self._proc.start(sys.executable, ["--run-lan-server"])
        else:
            self._proc.start(self._python_executable(), [str(self._server_script)])
        if not self._proc.waitForStarted(5000):
            self.logLine.emit("Не вдалося запустити сервер")
            return
        self._poll_timer.start()
        self._ws_open_timer.start(600)
        self.serverStateChanged.emit()

    def _python_executable(self) -> str:
        return sys.executable

    @Slot()
    def stopServer(self) -> None:
        self._poll_timer.stop()
        self._ws.abort()
        if self._proc.state() != QProcess.ProcessState.NotRunning:
            self._proc.terminate()
            if not self._proc.waitForFinished(3000):
                self._proc.kill()
        self.serverStateChanged.emit()
