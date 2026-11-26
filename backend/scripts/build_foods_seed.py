"""Builds backend/data/foods_seed.json from the raw USDA CSV downloads.

Run from the backend/ folder (virtual environment active):
    python scripts/build_foods_seed.py
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.services.usda_build import build_seed  # noqa: E402

data_dir = Path(__file__).resolve().parents[1] / "data"
summary = build_seed(data_dir / "usda_raw", data_dir / "foods_seed.json")
print(json.dumps(summary, indent=2, ensure_ascii=False))
print(f"\nWrote {data_dir / 'foods_seed.json'}")
print("Next: python scripts/import_foods.py   (loads it into the database)")
