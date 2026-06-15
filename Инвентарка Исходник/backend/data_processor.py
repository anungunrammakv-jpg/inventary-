# data_processor.py
import xlrd2
from openpyxl import Workbook, load_workbook
from openpyxl.utils import get_column_letter
from pathlib import Path


def normalize(val) -> str:
    """Принудительно делаем из всего строку. Никаких фокусов с датами."""
    if val is None: 
        return ""
    if isinstance(val, float):
        return str(int(val)) if val == int(val) else str(val)
    return str(val).strip()


def read_invoice_excel(path: str) -> list:
    """
    Читає XLS/XLSX файл накладної.
    Колонки (1-based): 4=код, 5=штрихкод, 7=імей, 9=кількість.
    Повертає список кортежів (code, barcode, imei, quantity).
    """
    ext = Path(path).suffix.lower()
    if ext == ".xlsx":
        return _read_invoice_xlsx(path)
    return _read_invoice_xls(path)


def _read_invoice_xls(path: str) -> list:
    """Читає .xls через xlrd2."""
    book = open_book(path)
    sh = book.sheet_by_index(0)
    rows = []
    for r in range(sh.nrows):
        if sh.ncols < 9:
            continue
        code = normalize(sh.cell_value(r, 3))
        barcode = normalize(sh.cell_value(r, 4))
        imei = normalize(sh.cell_value(r, 6))
        qty_val = sh.cell_value(r, 8)
        try:
            qty = int(float(str(qty_val).replace(",", "."))) if qty_val is not None and str(qty_val).strip() else 1
        except (ValueError, TypeError):
            qty = 1
        if not (code or barcode or imei):
            continue
        rows.append((code, barcode, imei, qty))
    return rows


def _read_invoice_xlsx(path: str) -> list:
    """Читає .xlsx через openpyxl."""
    wb = load_workbook(path, read_only=True, data_only=True)
    ws = wb.active
    rows = []
    for row in ws.iter_rows(min_row=1, max_col=9, values_only=True):
        row = list(row) if row else []
        while len(row) < 9:
            row.append(None)
        code = normalize(row[3])
        barcode = normalize(row[4])
        imei = normalize(row[6])
        qty_val = row[8]
        try:
            qty = int(float(str(qty_val).replace(",", "."))) if qty_val is not None and str(qty_val).strip() else 1
        except (ValueError, TypeError):
            qty = 1
        if not (code or barcode or imei):
            continue
        rows.append((code, barcode, imei, qty))
    wb.close()
    return rows


def open_book(path: str, formatting: bool = False):
    """Відкриває .xls через xlrd2. Якщо кодування не підходить — перебирає варіанти."""
    for enc in ["cp1251", "cp866", "utf-8", "koi8-r", "latin1"]:
        try:
            return xlrd2.open_workbook(path, formatting_info=formatting, encoding_override=enc)
        except Exception:
            continue
    raise RuntimeError(f"Не вдалося прочитати файл: {path}\nМожливо він пошкоджений або це взагалі не Excel.")

def process_data(path_obsh: str, path_imei: str, path_sverka: str) -> list:
    obsh_data = []
    if path_obsh and str(path_obsh).strip():
        book_obsh = open_book(path_obsh)
        sh_obsh = book_obsh.sheet_by_index(0)
        
        for r in range(sh_obsh.nrows):
            if sh_obsh.ncols < 5 or all(not str(sh_obsh.cell_value(r, c)).strip() for c in [1, 2, 3, 4]):
                continue
            obsh_data.append([normalize(sh_obsh.cell_value(r, c)) for c in range(sh_obsh.ncols)])

    imei_data = []
    if path_imei and str(path_imei).strip():
        book_imei = open_book(path_imei, formatting=True)
        sh_imei = book_imei.sheet_by_index(0)
        merged = sh_imei.merged_cells
        
        def is_merged(row_idx):
            for (row_lo, row_hi, col_lo, col_hi) in merged:
                if row_lo <= row_idx < row_hi and col_lo == 0 and col_hi >= 5:
                    return True
            return False

        for r in range(sh_imei.nrows):
            if is_merged(r):
                continue
            max_cols = min(sh_imei.ncols, 7)
            row = [normalize(sh_imei.cell_value(r, c)) for c in range(max_cols)]
            row.extend([""] * (9 - len(row))) 
            
            val_a = row[0]
            if val_a and " " not in val_a:
                row[8] = val_a
                row[0] = ""
            imei_data.append(row)

    imei_col_a = {row[0] for row in imei_data if row[0]}
    merged_data = [row for row in obsh_data if (row[0] if len(row) > 0 else "") not in imei_col_a]
    merged_data.extend(imei_data)

    if not merged_data:
        return []

    lookup = {}
    if path_sverka and str(path_sverka).strip():
        book_sverka = open_book(path_sverka)
        sh_sverka = book_sverka.sheet_by_index(0)
        
        for r in range(sh_sverka.nrows):
            if sh_sverka.ncols > 3:
                key = normalize(sh_sverka.cell_value(r, 1))
                val = normalize(sh_sverka.cell_value(r, 3))
                if key:
                    lookup[key] = val

    for row in merged_data:
        row.extend([""] * (10 - len(row))) 
        key = row[1]
        if key in lookup:
            row[9] = lookup[key]

    last_col1 = ""
    for row in merged_data:
        val_a = row[0]
        if val_a:
            last_col1 = val_a
        elif last_col1:
            row[0] = last_col1

    return merged_data

def save_to_txt_and_format(final_data, output_path):
    COL_ORDER = [0, 1, 2, 8, 9, 5, 7]
    table_rows = []
    
    with open(output_path, 'w', encoding='utf-8') as f:
        for row in final_data:
            ordered_row = [row[src_col] if src_col < len(row) else "" for src_col in COL_ORDER]
            f.write("\t".join(ordered_row) + "\n")
            table_rows.append(ordered_row)
            
    return table_rows


def load_txt_file(path: str) -> list:
    """Читає TXT-файл бази. Повертає список рядків (списки значень)."""
    with open(path, "r", encoding="utf-8") as f:
        lines = f.readlines()
    return [line.strip().split("\t") for line in lines if line.strip()]


def prepare_db_rows(table_data):
    prepared = []
    for row in table_data:
        while len(row) < 7:
            row.append("")
        name, tdb, partno, imei, barcode, fact, zibrano = row[0], row[1], row[2], row[3], row[4], row[5], row[6]
        try:
            fac_val = int(float(str(fact).replace(",", "."))) if str(fact).strip() else 0
        except ValueError:
            fac_val = 0
        try:
            zib_val = int(float(str(zibrano).replace(",", "."))) if str(zibrano).strip() else 0
        except ValueError:
            zib_val = 0
        diff = str(zib_val - fac_val) if (fac_val or zib_val) else ""
        prepared.append([name, tdb, partno, imei, barcode, fact, zibrano, diff, ""])
    return prepared


def export_to_excel_plain(path: str, db_rows: list, scan_rows: list, invoice_rows: list) -> None:
    wb = Workbook()
    scan_sheet = wb.active
    scan_sheet.title = "Скан"
    db_sheet = wb.create_sheet("База")
    inv_sheet = wb.create_sheet("Накладна")

    scan_headers = ["Час", "Товар", "ТДБ", "partno", "Імей", "Штрихкод", "1с", "К-сть", "Факт", "Різниця", "Коментар"]
    db_headers = ["Товар", "Код ТДБ", "partno", "Імей", "Штрихкод", "1с", "Факт", "Різниця", "Коментар"]
    inv_headers = ["Код", "Штрихкод", "Імей", "Кількість"]

    for c, h in enumerate(scan_headers, 1):
        scan_sheet.cell(row=1, column=c, value=h)
    for r, row in enumerate(scan_rows or [], 2):
        for c, val in enumerate(row[:11], 1):
            scan_sheet.cell(row=r, column=c, value=str(val) if val is not None else "")
    for col in range(1, len(scan_headers) + 1):
        scan_sheet.column_dimensions[get_column_letter(col)].width = 12

    for c, h in enumerate(db_headers, 1):
        db_sheet.cell(row=1, column=c, value=h)
    for r, row in enumerate(db_rows or [], 2):
        for c, val in enumerate(row[:9], 1):
            db_sheet.cell(row=r, column=c, value=str(val) if val is not None else "")
    for col in range(1, len(db_headers) + 1):
        db_sheet.column_dimensions[get_column_letter(col)].width = 12

    for c, h in enumerate(inv_headers, 1):
        inv_sheet.cell(row=1, column=c, value=h)
    for r, row in enumerate(invoice_rows or [], 2):
        for c, val in enumerate(row[:4], 1):
            inv_sheet.cell(row=r, column=c, value=str(val) if val is not None else "")
    for col in range(1, len(inv_headers) + 1):
        inv_sheet.column_dimensions[get_column_letter(col)].width = 12

    wb.save(path)
