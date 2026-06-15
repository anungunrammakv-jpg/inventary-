#!/usr/bin/env python3
"""Точка входу для дочірнього процесу uvicorn (LAN API). Запуск з InventoryPro_QML/."""

import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

os.chdir(ROOT)


def main() -> None:
    import uvicorn

    port = int(os.environ.get("KVSHOP_API_PORT", "8787"))
    if not (os.environ.get("KVSHOP_API_TOKEN") or "").strip():
        print("KVSHOP_API_TOKEN is required", file=sys.stderr)
        sys.exit(1)
    uvicorn.run(
        "backend.api.app:app",
        host="0.0.0.0",
        port=port,
        workers=1,
        reload=False,
        log_level="info",
    )


if __name__ == "__main__":
    main()
