#!/usr/bin/env python3
from __future__ import annotations

import sys
from pathlib import Path

BOT_DIR = Path(__file__).resolve().parent
if str(BOT_DIR) not in sys.path:
    sys.path.insert(0, str(BOT_DIR))

from src.main import main

if __name__ == "__main__":
    raise SystemExit(main())
