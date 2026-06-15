"""Compatibility wrapper for the shared SQLite undo journal."""

from __future__ import annotations

from typing import Any

from backend.undo_log import pop_undo_entry, push_undo_entry


def push(entry: dict[str, Any]) -> None:
    push_undo_entry(entry)


def pop() -> dict[str, Any] | None:
    return pop_undo_entry()
