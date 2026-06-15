from __future__ import annotations

import asyncio
import json
import os
import threading
from pathlib import Path

from fastapi import BackgroundTasks, Depends, FastAPI, File, HTTPException, UploadFile, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse, Response, StreamingResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field
from starlette.concurrency import run_in_threadpool

from backend.api.dependencies import get_expected_token, verify_api_token
from backend.api.scan_apply import (
    apply_undo_entry,
    delete_db_rows_by_indices,
    delete_scan_rows_by_indices,
    update_scan_cell_db,
)
from backend.api import scan_undo
from backend.db_manager import get_all_items, get_scan_history_with_items
from backend.scanner_logic import process_barcode, process_invoice_row

ROOT = Path(__file__).resolve().parents[2]
WEB_PUBLIC = ROOT / "web" / "public"

# Режим скану для веб-клієнта (окремо від Qt ModeController).
_web_box = False
_web_wh = False


class ConnectionManager:
    def __init__(self) -> None:
        self._connections: list[WebSocket] = []

    def register(self, websocket: WebSocket) -> None:
        """Додає вже прийнятий (accept) сокет після успішної WS-авторизації."""
        self._connections.append(websocket)

    def disconnect(self, websocket: WebSocket) -> None:
        if websocket in self._connections:
            self._connections.remove(websocket)

    async def broadcast_json(self, data: dict) -> None:
        dead: list[WebSocket] = []
        for ws in self._connections:
            try:
                await ws.send_json(data)
            except Exception:
                dead.append(ws)
        for d in dead:
            self.disconnect(d)


manager = ConnectionManager()

app = FastAPI(title="KvShop Inventory LAN API", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


async def _broadcast_refresh() -> None:
    await manager.broadcast_json({"type": "data_changed"})


@app.get("/api/ping")
def api_ping() -> dict:
    return {"ok": True}


@app.get("/api/health", dependencies=[Depends(verify_api_token)])
def api_health() -> dict:
    return {"ok": True, "db": str(ROOT)}


@app.post("/api/notify/data-changed", dependencies=[Depends(verify_api_token)])
async def api_notify_data_changed(bg: BackgroundTasks) -> dict:
    """Десктоп після прямих змін БД просить розсилку — веб-клієнти оновлять таблиці."""
    bg.add_task(_broadcast_refresh)
    return {"ok": True}


@app.get("/api/items", dependencies=[Depends(verify_api_token)])
def api_items() -> list[dict]:
    return get_all_items()


@app.get("/api/scans", dependencies=[Depends(verify_api_token)])
def api_scans() -> list[dict]:
    return get_scan_history_with_items()


class ScanBody(BaseModel):
    barcode: str = ""
    box: bool | None = None
    warehouse: bool | None = None


@app.post("/api/scan", dependencies=[Depends(verify_api_token)])
async def api_scan(body: ScanBody, bg: BackgroundTasks) -> dict:
    global _web_box, _web_wh
    ident = str(body.barcode or "").strip()
    if not ident:
        raise HTTPException(400, "Empty barcode")
    is_box = body.box if body.box is not None else _web_box
    is_wh = body.warehouse if body.warehouse is not None else _web_wh

    def _do() -> dict:
        res = process_barcode(ident, bool(is_box), bool(is_wh))
        if res.get("status") == "error":
            return res
        scan_undo.push(
            {
                "scan_id": res.get("scan_id"),
                "undo_updates": res.get("undo_updates", []),
            }
        )
        return res

    res = await run_in_threadpool(_do)
    if res.get("status") == "error":
        raise HTTPException(400, res.get("message", "Scan failed"))
    bg.add_task(_broadcast_refresh)
    return {"status": res.get("status", "success"), "scan_id": res.get("scan_id")}


@app.post("/api/undo", dependencies=[Depends(verify_api_token)])
async def api_undo(bg: BackgroundTasks) -> dict:
    entry = scan_undo.pop()
    if not entry:
        raise HTTPException(400, "Nothing to undo")

    def _do() -> None:
        apply_undo_entry(entry)

    await run_in_threadpool(_do)
    bg.add_task(_broadcast_refresh)
    return {"ok": True}


class PatchDbBody(BaseModel):
    item_id: int
    field: str
    value: str = ""


@app.patch("/api/db/cell", dependencies=[Depends(verify_api_token)])
async def api_patch_db_cell(body: PatchDbBody, bg: BackgroundTasks) -> dict:
    from backend.db_manager import get_connection, update_item_cell

    field = str(body.field or "").strip()
    if field not in {"name", "tdb", "partno", "imei", "barcode", "fact", "comment"}:
        raise HTTPException(400, "Invalid field")

    def _do() -> None:
        with get_connection() as conn:
            c = conn.cursor()
            update_item_cell(c, int(body.item_id), field, str(body.value or ""))

    await run_in_threadpool(_do)
    bg.add_task(_broadcast_refresh)
    return {"ok": True}


class PatchScanBody(BaseModel):
    scan_id: int
    item_id: int
    field: str
    value: str = ""


@app.patch("/api/scan/cell", dependencies=[Depends(verify_api_token)])
async def api_patch_scan_cell(body: PatchScanBody, bg: BackgroundTasks) -> dict:
    field = str(body.field or "").strip()
    if field not in {"time", "qty", "name", "tdb", "partno", "imei", "barcode", "fact", "comment"}:
        raise HTTPException(400, "Invalid field")

    def _do() -> None:
        update_scan_cell_db(int(body.scan_id), int(body.item_id), field, str(body.value or ""))

    await run_in_threadpool(_do)
    bg.add_task(_broadcast_refresh)
    return {"ok": True}


class DeleteBody(BaseModel):
    indices: list[int] = Field(default_factory=list)


@app.post("/api/db/delete-rows", dependencies=[Depends(verify_api_token)])
async def api_delete_db_rows(body: DeleteBody, bg: BackgroundTasks) -> dict:
    def _do() -> None:
        delete_db_rows_by_indices(body.indices)

    await run_in_threadpool(_do)
    bg.add_task(_broadcast_refresh)
    return {"ok": True}


@app.post("/api/scans/delete-rows", dependencies=[Depends(verify_api_token)])
async def api_delete_scan_rows(body: DeleteBody, bg: BackgroundTasks) -> dict:
    def _do() -> None:
        delete_scan_rows_by_indices(body.indices)

    await run_in_threadpool(_do)
    bg.add_task(_broadcast_refresh)
    return {"ok": True}


class ModeBody(BaseModel):
    box: bool = False
    warehouse: bool = False


@app.get("/api/mode", dependencies=[Depends(verify_api_token)])
def api_mode_get() -> dict:
    b, w = _web_box, _web_wh
    if b and w:
        w = False
    return {"box": b, "warehouse": w}


@app.put("/api/mode", dependencies=[Depends(verify_api_token)])
async def api_mode_put(body: ModeBody, bg: BackgroundTasks) -> dict:
    global _web_box, _web_wh
    box = bool(body.box)
    wh = bool(body.warehouse)
    if box and wh:
        wh = False
    _web_box = box
    _web_wh = wh
    bg.add_task(_broadcast_refresh)
    return {"box": _web_box, "warehouse": _web_wh}


@app.get("/api/search", dependencies=[Depends(verify_api_token)])
def api_search(q: str = "", tab: str = "scan") -> dict:
    from backend.search import ITEMS_SEARCH_KEYS, SCAN_SEARCH_KEYS, search_in_rows

    query = str(q or "").strip()
    if not query:
        return {"matches": [], "noResults": True}
    if tab == "db":
        rows = get_all_items()
        keys = ITEMS_SEARCH_KEYS
    else:
        rows = get_scan_history_with_items()
        keys = SCAN_SEARCH_KEYS
    matches = search_in_rows(rows, query, keys)
    return {"matches": matches, "noResults": len(matches) == 0}


class InvoiceLine(BaseModel):
    code: str = ""
    qty: int = 1


class InvoicePasteBody(BaseModel):
    lines: list[InvoiceLine] = Field(default_factory=list)


@app.post("/api/invoice/lines", dependencies=[Depends(verify_api_token)])
async def api_invoice_lines(body: InvoicePasteBody, bg: BackgroundTasks) -> dict:
    def _do() -> tuple[int, int]:
        ok = 0
        err = 0
        for line in body.lines:
            ident = str(line.code or "").strip()
            if not ident:
                continue
            qty = max(1, int(line.qty or 1))
            res = process_invoice_row(ident, qty)
            if res.get("status") != "error":
                ok += 1
                scan_undo.push(
                    {
                        "scan_id": res.get("scan_id"),
                        "undo_updates": res.get("undo_updates", []),
                    }
                )
            else:
                err += 1
        return ok, err

    ok, err = await run_in_threadpool(_do)
    bg.add_task(_broadcast_refresh)
    return {"ok": ok, "errors": err}


@app.get("/api/qr.png", dependencies=[Depends(verify_api_token)])
def api_qr_png(url: str = "") -> Response:
    """PNG QR для веб-сайдбару (як у десктопі); url — повний або відносний Open URL."""
    import io

    target = (url or "").strip() or "/"
    try:
        import segno
    except ImportError:
        raise HTTPException(503, detail="segno not installed")
    try:
        q = segno.make(target, error="m")
    except Exception as e:
        raise HTTPException(400, detail=str(e)) from e
    buf = io.BytesIO()
    q.save(buf, kind="png", scale=4, dark="#2a2c33", light="#faf9f5")
    return Response(content=buf.getvalue(), media_type="image/png")


@app.get("/api/export/xlsx", dependencies=[Depends(verify_api_token)])
async def api_export_xlsx() -> StreamingResponse:
    import tempfile

    from backend.data_processor import export_to_excel_plain

    def _build() -> bytes:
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
        with tempfile.NamedTemporaryFile(suffix=".xlsx", delete=False) as tf:
            path = tf.name
        try:
            export_to_excel_plain(path, db_list, scan_list, [])
            return Path(path).read_bytes()
        finally:
            Path(path).unlink(missing_ok=True)

    data = await run_in_threadpool(_build)
    return StreamingResponse(
        iter([data]),
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={"Content-Disposition": 'attachment; filename="export.xlsx"'},
    )


@app.post("/api/invoice/upload", dependencies=[Depends(verify_api_token)])
async def api_invoice_upload(bg: BackgroundTasks, file: UploadFile = File(...)) -> dict:
    import tempfile

    from backend.logic_invoice import process_invoice_file

    content = await file.read()
    with tempfile.NamedTemporaryFile(suffix=".xlsx", delete=False) as tf:
        tf.write(content)
        tmp_path = tf.name
    try:

        def _do() -> tuple[bool, str, list]:
            stack: list = []
            log: list = []
            lock = threading.Lock()
            ok, msg = process_invoice_file(tmp_path, stack, log, lock)
            return ok, msg, list(stack)

        ok, msg, entries = await run_in_threadpool(_do)
        for e in entries:
            scan_undo.push(e)
        bg.add_task(_broadcast_refresh)
        return {"ok": bool(ok), "message": msg}
    finally:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass


@app.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket) -> None:
    await websocket.accept()
    expected = get_expected_token()
    if not expected:
        await websocket.close(code=4401)
        return
    try:
        raw = await asyncio.wait_for(websocket.receive_text(), timeout=10.0)
    except asyncio.TimeoutError:
        await websocket.close(code=4401)
        return
    try:
        msg = json.loads(raw)
    except json.JSONDecodeError:
        await websocket.close(code=4401)
        return
    if msg.get("type") != "auth" or str(msg.get("token") or "") != expected:
        await websocket.close(code=4401)
        return
    manager.register(websocket)
    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        manager.disconnect(websocket)


if WEB_PUBLIC.is_dir():
    app.mount("/", StaticFiles(directory=str(WEB_PUBLIC), html=True), name="web")
else:

    @app.get("/", include_in_schema=False)
    def web_public_missing() -> HTMLResponse:
        return HTMLResponse(
            status_code=503,
            content=(
                "<!DOCTYPE html><html><head><meta charset='utf-8'><title>KvShop</title></head><body>"
                "<h1>Веб-інтерфейс недоступний</h1>"
                "<p>Не знайдено папку зі статикою. Очікувалось:</p>"
                f"<pre>{WEB_PUBLIC}</pre>"
                "<p>Запускайте сервер з каталогу проєкту InventoryPro_QML.</p>"
                "</body></html>"
            ),
        )

