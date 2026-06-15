# db_manager.py
import os
import sqlite3
import threading
from contextlib import contextmanager
from pathlib import Path

def _get_db_path():
    program_data = os.environ.get("PROGRAMDATA", "").strip()
    base = Path(program_data) if program_data else Path.home() / "AppData" / "Local"
    data_dir = base / "InventoryPro"
    data_dir.mkdir(parents=True, exist_ok=True)
    return data_dir / "inventory.db"


DB_PATH = _get_db_path()

# Один lock на всі з’єднання (Qt + uvicorn) до одного файлу SQLite.
# RLock — реентерабельний: один потік може взяти його вкладено без deadlock.
_db_lock = threading.RLock()


@contextmanager
def get_connection():
    _db_lock.acquire()
    conn = sqlite3.connect(DB_PATH, check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.create_function("PYLOWER", 1, lambda v: v.lower() if isinstance(v, str) else v)
    try:
        try:
            conn.execute("PRAGMA journal_mode=WAL")
        except sqlite3.Error:
            pass
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()
        _db_lock.release()

def init_db():
    """Создает таблицы, если их нет."""
    with get_connection() as conn:
        c = conn.cursor()
        
        c.execute('''
            CREATE TABLE IF NOT EXISTS items (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT,
                tdb TEXT,
                partno TEXT,
                imei TEXT,
                barcode TEXT,
                fact INTEGER DEFAULT 0,
                zibrano INTEGER DEFAULT 0,
                diff INTEGER DEFAULT 0,
                comment TEXT
            )
        ''')
        
        c.execute('''
            CREATE TABLE IF NOT EXISTS scan_history (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                item_id INTEGER,
                time TEXT,
                qty INTEGER DEFAULT 1,
                icon TEXT,
                FOREIGN KEY(item_id) REFERENCES items(id) ON DELETE CASCADE
            )
        ''')
        
        c.execute('''
            CREATE TABLE IF NOT EXISTS settings (
                key TEXT PRIMARY KEY,
                value TEXT
            )
        ''')

        c.execute('''
            CREATE TABLE IF NOT EXISTS undo_log (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                scan_id INTEGER,
                payload TEXT NOT NULL,
                created_at TEXT DEFAULT CURRENT_TIMESTAMP
            )
        ''')
        
        c.execute('CREATE INDEX IF NOT EXISTS idx_items_tdb ON items(tdb)')
        c.execute('CREATE INDEX IF NOT EXISTS idx_items_barcode ON items(barcode)')
        c.execute('CREATE INDEX IF NOT EXISTS idx_items_imei ON items(imei)')
        c.execute('CREATE INDEX IF NOT EXISTS idx_items_partno ON items(partno)')
        c.execute('CREATE INDEX IF NOT EXISTS idx_items_name ON items(name)')
        c.execute('CREATE INDEX IF NOT EXISTS idx_undo_log_scan_id ON undo_log(scan_id)')

def clear_all_inventory():
    """Повне очищення товарів та історії сканів."""
    with get_connection() as conn:
        c = conn.cursor()
        c.execute('DELETE FROM scan_history')
        c.execute('DELETE FROM items')

def clear_and_insert_items(rows):
    """Очищает старую базу и загружает новый файл."""
    with get_connection() as conn:
        c = conn.cursor()
        c.execute('DELETE FROM scan_history')
        c.execute('DELETE FROM items')
        
        c.executemany('''
            INSERT INTO items (name, tdb, partno, imei, barcode, fact, zibrano, diff, comment)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''', rows)

def get_all_items():
    with get_connection() as conn:
        c = conn.cursor()
        c.execute('SELECT * FROM items ORDER BY id ASC')
        return [dict(row) for row in c.fetchall()]

def get_scan_history_with_items():
    """Возвращает историю сканирований вместе с данными товара (JOIN)."""
    with get_connection() as conn:
        c = conn.cursor()
        c.execute('''
            SELECT s.id as scan_id, s.time, s.qty, s.icon, 
                   i.* FROM scan_history s
            JOIN items i ON s.item_id = i.id
            ORDER BY s.id DESC
        ''')
        return [dict(row) for row in c.fetchall()]


def get_scan_joined_by_scan_id(scan_id: int):
    """Один рядок історії скану з JOIN items (як у get_scan_history_with_items)."""
    with get_connection() as conn:
        c = conn.cursor()
        c.execute(
            """
            SELECT s.id as scan_id, s.time, s.qty, s.icon,
                   i.* FROM scan_history s
            JOIN items i ON s.item_id = i.id
            WHERE s.id = ?
            """,
            (int(scan_id),),
        )
        row = c.fetchone()
        return dict(row) if row else None


def get_item_dict(item_id: int):
    """Повний рядок items за id."""
    with get_connection() as conn:
        c = conn.cursor()
        c.execute("SELECT * FROM items WHERE id=?", (int(item_id),))
        row = c.fetchone()
        return dict(row) if row else None


def update_item_cell(c, item_id: int, field: str, new_value: str) -> None:
    """Оновлює одне поле рядка items; new_value — вже обрізаний рядок для текстових полів."""
    from backend.formatting import safe_int

    allowed_fields = {"name", "tdb", "partno", "imei", "barcode", "comment"}
    if field in allowed_fields:
        c.execute(f"UPDATE items SET {field}=? WHERE id=?", (new_value, item_id))
    elif field == "fact":
        val = max(0, safe_int(new_value))
        c.execute(f"UPDATE items SET {field}=? WHERE id=?", (val, item_id))
        c.execute("SELECT fact, zibrano FROM items WHERE id=?", (item_id,))
        curr = c.fetchone()
        if curr:
            diff = safe_int(curr["zibrano"]) - safe_int(curr["fact"])
            c.execute("UPDATE items SET diff=? WHERE id=?", (diff, item_id))


init_db()
