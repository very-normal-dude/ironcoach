"""Loads foods_seed.json and custom_foods.csv into the database. Safe to re-run.

Run from the backend/ folder (virtual environment active):
    python scripts/import_foods.py
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.database import SessionLocal, engine  # noqa: E402
from app.migrations import initialize_database
from app.services.food_import import import_foods  # noqa: E402

initialize_database(engine)
with SessionLocal() as db:
    report = import_foods(db)

print(f"Added {report['added']}, updated {report['updated']}, skipped {len(report['skipped'])}")
for line in report["skipped"]:
    print("  skipped ->", line)
