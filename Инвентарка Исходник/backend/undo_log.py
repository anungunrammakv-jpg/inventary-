"""Shared undo journal stored in SQLite.

Both desktop controllers and LAN API use this module, so "undo last" sees
the same history regardless of where the scan was created.
"""

from __future__ import annotations

import json
from typing import Any

from backend.db_manager import get_connection


def _scan_id_from_entry(entry: dict[str, Any]) -> int | None:
    value = entry.get("scan_id")
    if value is None or value == "":
        return None
    try:
        scan_id = int(value)
    except (TypeError, ValueError):
        return None
    return scan_id if scan_id > 0 else None


def push_undo_entry(entry: dict[str, Any]) -> None:
    scan_id = _scan_id_from_entry(entry)
    payload = json.dumps(entry, ensure_ascii=False, separators=(",", ":"))
    with get_connection() as conn:
        c = conn.cursor()
        c.execute(
            "INSERT INTO undo_log (scan_id, payload) VALUES (?, ?)",
            (scan_id, payload),
        )


def _entry_from_payload(payload: str) -> dict[str, Any] | None:
    try:
        entry = json.loads(payload)
    except (TypeError, json.JSONDecodeError):
        return None
    return entry if isinstance(entry, dict) else None


def pop_undo_entry() -> dict[str, Any] | None:
    with get_connection() as conn:
        conn.execute("BEGIN IMMEDIATE")
        c = conn.cursor()
        c.execute("SELECT id, payload FROM undo_log ORDER BY id DESC LIMIT 1")
        row = c.fetchone()
        if not row:
            return None
        c.execute("DELETE FROM undo_log WHERE id=?", (int(row["id"]),))
        return _entry_from_payload(row["payload"])


def pop_undo_entry_for_scan(scan_id: int) -> dict[str, Any] | None:
    sid = int(scan_id)
    with get_connection() as conn:
        conn.execute("BEGIN IMMEDIATE")
        c = conn.cursor()
        c.execute(
            "SELECT id, payload FROM undo_log WHERE scan_id=? ORDER BY id DESC LIMIT 1",
            (sid,),
        )
        row = c.fetchone()
        if not row:
            return None
        c.execute("DELETE FROM undo_log WHERE id=?", (int(row["id"]),))
        return _entry_from_payload(row["payload"])


def clear_undo_log() -> None:
    with get_connection() as conn:
        conn.execute("DELETE FROM undo_log")


def has_undo_entries() -> bool:
    with get_connection() as conn:
        c = conn.cursor()
        c.execute("SELECT 1 FROM undo_log LIMIT 1")
        return c.fetchone() is not None


class UndoLogAdapter:
    """List-like adapter for legacy controller wiring."""

    def append(self, entry: dict[str, Any]) -> None:
        push_undo_entry(entry)

    def clear(self) -> None:
        clear_undo_log()

    def __bool__(self) -> bool:
        return has_undo_entries()
