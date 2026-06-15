# logic_invoice.py
from backend.data_processor import read_invoice_excel
from backend.scanner_logic import process_invoice_row

def process_invoice_file(path: str, undo_stack: list, invoice_data_log: list, state_lock):
    path = (path or "").strip().strip('"')
    try:
        rows = read_invoice_excel(path)
        if not rows:
            return False, "У файлі немає даних"
            
        add_count = 0
        for (code, barcode, imei, qty) in rows:
            ident = str(imei or barcode or code or "").strip()
            if not ident: continue
            
            res = process_invoice_row(ident, qty)
            if res.get("status") != "error":
                add_count += 1
                with state_lock:
                    undo_stack.append({
                        "scan_id": res.get("scan_id"),
                        "undo_updates": res.get("undo_updates", [])
                    })
                invoice_data_log.append([str(code or ""), str(barcode or ""), str(imei or ""), str(qty)])
                
        return True, f"+{add_count} записів"
    except Exception as ex:
        return False, str(ex)
