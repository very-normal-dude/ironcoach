"""Arabic text for the bundled catalog, keyed by stable upstream IDs."""

import json
from pathlib import Path

DATA_DIR = Path(__file__).resolve().parents[2] / "data"

EXERCISES_AR = json.loads((DATA_DIR / "exercises_ar.json").read_text(encoding="utf-8"))
FOODS_AR = json.loads((DATA_DIR / "foods_ar.json").read_text(encoding="utf-8"))
