"""Чиста логіка пошуку по списку рядків — без Qt-залежностей.

Використовується і десктопом (через моделі ItemsTableModel/ScanTableModel),
і LAN-сервером (через /api/search), щоб уникнути створення QObject у потоці
uvicorn без QApplication.
"""

from __future__ import annotations

from typing import Iterable, Sequence


ITEMS_SEARCH_KEYS: tuple[str, ...] = (
    "name",
    "tdb",
    "partno",
    "imei",
    "barcode",
    "fact",
    "zibrano",
    "diff",
    "comment",
)

SCAN_SEARCH_KEYS: tuple[str, ...] = (
    "name",
    "tdb",
    "partno",
    "imei",
    "barcode",
    "time",
    "comment",
    "qty",
    "fact",
    "zibrano",
    "diff",
)


def search_in_rows(
    rows: Sequence[dict] | Iterable[dict],
    query: str,
    keys: Sequence[str],
) -> list[int]:
    q = (query or "").strip().casefold()
    if not q:
        return []
    matches: list[int] = []
    for i, row in enumerate(rows):
        for key in keys:
            cell = str(row.get(key, "") or "").strip().casefold()
            if q in cell:
                matches.append(i)
                break
    return matches
