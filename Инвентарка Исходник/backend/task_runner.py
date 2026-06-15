from __future__ import annotations

import traceback
from collections.abc import Callable
from typing import Any

from PySide6.QtCore import QObject, QRunnable, QThreadPool, Signal, Slot


class TaskSignals(QObject):
    finished = Signal(str, object)
    failed = Signal(str, str)


class BackgroundTask(QRunnable):
    def __init__(self, name: str, fn: Callable[..., Any], *args, **kwargs) -> None:
        super().__init__()
        self.name = name
        self.fn = fn
        self.args = args
        self.kwargs = kwargs
        self.signals = TaskSignals()

    @Slot()
    def run(self) -> None:
        try:
            result = self.fn(*self.args, **self.kwargs)
        except Exception:
            self.signals.failed.emit(self.name, traceback.format_exc())
            return
        self.signals.finished.emit(self.name, result)


def run_background(name: str, fn: Callable[..., Any], *args, **kwargs) -> BackgroundTask:
    task = BackgroundTask(name, fn, *args, **kwargs)
    QThreadPool.globalInstance().start(task)
    return task
