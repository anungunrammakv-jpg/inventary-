"""DB-only helpers for API (mirror ScanController SQL, no Qt)."""

from __future__ import annotations

from backend.db_manager import get_connection, get_all_items, update_item_cell
from backend.formatting import safe_int
from backend.undo_log import pop_undo_entry_for_scan


def apply_undo_entry(entry: dict) -> None:
    with get_connection() as conn:
        c = conn.cursor()
        _apply_undo_updates_cursor(c, entry.get("undo_updates", []))
        scan_id = entry.get("scan_id")
        if scan_id:
            c.execute("DELETE FROM scan_history WHERE id=?", (int(scan_id),))


def _apply_undo_updates_cursor(c, undo_updates) -> None:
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


def update_scan_cell_db(scan_id: int, item_id: int, field: str, new_value: str) -> None:
    new_value = str(new_value or "").strip()
    if field in ("time", "qty") and int(scan_id or 0) <= 0:
        return
    if field not in ("time", "qty"):
        with get_connection() as conn:
            c = conn.cursor()
            update_item_cell(c, item_id, field, new_value)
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


def delete_scan_rows_by_indices(row_indices: list[int]) -> None:
    """Mirror ScanController.deleteRows using list indices into current scan model order."""
    from backend.db_manager import get_scan_history_with_items

    rows = get_scan_history_with_items()
    if not row_indices:
        return
    uniq = sorted({int(i) for i in row_indices})
    plans: list[tuple[int, int, int]] = []
    for idx in uniq:
        if idx < 0 or idx >= len(rows):
            continue
        row = rows[idx]
        sid = row.get("scan_id")
        if sid is None or sid == "":
            continue
        scan_id = int(sid)
        item_id = int(row.get("id", 0) or 0)
        qty = safe_int(row.get("qty", 1))
        plans.append((scan_id, item_id, qty))

    seen_scan: set[int] = set()
    work: list[tuple[int, int, int, dict | None]] = []
    for scan_id, item_id, qty in plans:
        if scan_id in seen_scan:
            continue
        seen_scan.add(scan_id)
        entry = pop_undo_entry_for_scan(scan_id)
        work.append((scan_id, item_id, qty, entry))

    with get_connection() as conn:
        c = conn.cursor()
        for scan_id, item_id, qty, entry in work:
            if entry:
                _apply_undo_updates_cursor(c, entry.get("undo_updates", []))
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


def delete_db_rows_by_indices(row_indices: list[int]) -> None:
    items = get_all_items()
    ids_to_del = [items[int(i)]["id"] for i in row_indices if 0 <= int(i) < len(items)]
    if not ids_to_del:
        return
    with get_connection() as conn:
        c = conn.cursor()
        c.executemany("DELETE FROM items WHERE id=?", [(i,) for i in ids_to_del])
