# scanner_logic.py
import datetime

from backend.db_manager import get_connection
from backend.formatting import safe_int


def process_barcode(barcode: str, is_box: bool, is_warehouse: bool) -> dict:
    ident = str(barcode).strip()
    if not ident:
        return {"status": "error", "message": "Порожній штрихкод"}

    ident_low = ident.lower()

    with get_connection() as conn:
        c = conn.cursor()

        c.execute(
            """SELECT id, imei FROM items
                     WHERE PYLOWER(barcode)=? OR PYLOWER(imei)=?
                        OR PYLOWER(tdb)=? OR PYLOWER(partno)=?
                        OR PYLOWER(name)=?""",
            (ident_low, ident_low, ident_low, ident_low, ident_low),
        )
        row = c.fetchone()

        is_new = False
        if not row:
            c.execute(
                """INSERT INTO items (name, tdb, partno, imei, barcode, fact, zibrano, diff, comment)
                         VALUES (?, ?, ?, ?, ?, 0, 0, 0, ?)""",
                ("Невідомий товар", "", "", "", ident, "Невідомий"),
            )
            item_id = c.lastrowid
            item_imei = ""
            is_new = True
        else:
            item_id = row["id"]
            item_imei = row["imei"]

        header_id = None
        if is_box or is_warehouse:
            c.execute(
                "SELECT id FROM items WHERE id <= ? AND (imei IS NULL OR imei = '') ORDER BY id DESC LIMIT 1",
                (item_id,),
            )
            h_row = c.fetchone()
            if h_row:
                header_id = h_row["id"]

        undo_updates = []

        def update_qty(i_id, delta):
            c.execute("SELECT fact, zibrano FROM items WHERE id=?", (i_id,))
            curr = c.fetchone()
            f_val, z_val = safe_int(curr["fact"]), safe_int(curr["zibrano"])
            new_z = max(0, z_val + delta)
            new_d = new_z - f_val
            c.execute("UPDATE items SET zibrano=?, diff=? WHERE id=?", (new_z, new_d, i_id))
            undo_updates.append({"id": i_id, "delta": delta})

        icon = ""
        if is_box:
            if header_id:
                update_qty(header_id, 1)
            icon = "BOX"
        elif is_warehouse:
            if header_id:
                update_qty(header_id, 1)
            update_qty(item_id, 1)
            icon = "BOX"
        else:
            update_qty(item_id, 1)
            if item_imei == ident:
                icon = "TEL"

        time_str = datetime.datetime.now().strftime("%H:%M:%S")
        c.execute(
            "INSERT INTO scan_history (item_id, time, qty, icon) VALUES (?, ?, 1, ?)",
            (item_id, time_str, icon),
        )
        scan_id = c.lastrowid

    return {
        "status": "unknown" if is_new else "success",
        "undo_updates": undo_updates,
        "scan_id": scan_id,
    }


def process_invoice_row(ident, quantity) -> dict:
    """Окремий оптимізований метод для імпорту накладних."""
    ident = str(ident).strip()
    quantity = max(1, safe_int(quantity))

    ident_low = ident.lower()

    with get_connection() as conn:
        c = conn.cursor()

        c.execute(
            """SELECT id FROM items
                     WHERE PYLOWER(barcode)=? OR PYLOWER(imei)=?
                        OR PYLOWER(tdb)=? OR PYLOWER(partno)=?
                        OR PYLOWER(name)=?""",
            (ident_low, ident_low, ident_low, ident_low, ident_low),
        )
        row = c.fetchone()

        is_new = False
        if not row:
            c.execute(
                """INSERT INTO items (name, tdb, partno, imei, barcode, fact, zibrano, diff, comment)
                         VALUES (?, ?, ?, ?, ?, 0, 0, 0, ?)""",
                ("Невідомий товар", "", "", "", ident, "Невідомий"),
            )
            item_id = c.lastrowid
            is_new = True
        else:
            item_id = row["id"]

        undo_updates = []
        c.execute("SELECT fact, zibrano FROM items WHERE id=?", (item_id,))
        curr = c.fetchone()
        f_val, z_val = safe_int(curr["fact"]), safe_int(curr["zibrano"])
        new_z = max(0, z_val + quantity)
        new_d = new_z - f_val
        c.execute("UPDATE items SET zibrano=?, diff=? WHERE id=?", (new_z, new_d, item_id))
        undo_updates.append({"id": item_id, "delta": quantity})

        time_str = datetime.datetime.now().strftime("%H:%M:%S")
        c.execute(
            "INSERT INTO scan_history (item_id, time, qty, icon) VALUES (?, ?, ?, ?)",
            (item_id, time_str, quantity, ""),
        )
        scan_id = c.lastrowid

    return {
        "status": "unknown" if is_new else "success",
        "undo_updates": undo_updates,
        "scan_id": scan_id,
    }
