from __future__ import annotations

from typing import Any


def safe_int(val: Any) -> int:
    try:
        return int(float(str(val).replace(",", ".")))
    except (ValueError, TypeError):
        return 0


def status_class_from_diff(row: dict[str, Any]) -> str:
    d = safe_int(row.get("diff", 0))
    if d == 0:
        return "status-ok"
    if d < 0:
        return "status-err"
    return "status-warn"
