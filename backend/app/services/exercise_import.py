"""Loads the bundled free-exercise-db dataset into the exercises table.

Data: https://github.com/yuhonas/free-exercise-db  (Unlicense / public domain)
The JSON file is bundled in backend/data/ so everyone gets identical data with no download.
Running the import twice is safe: existing rows are updated, not duplicated.
"""
import json
from pathlib import Path

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Exercise

DATA_FILE = Path(__file__).resolve().parents[2] / "data" / "free_exercise_db.json"


def import_exercises(db: Session, path: Path = DATA_FILE) -> int:
    """Returns how many NEW exercises were added."""
    records = json.loads(path.read_text(encoding="utf-8"))
    existing = {e.source_id: e for e in db.scalars(select(Exercise)) if e.source_id}

    added = 0
    for rec in records:
        primary = rec.get("primaryMuscles") or []
        values = dict(
            name=rec["name"],
            muscle_group=primary[0] if primary else "other",
            equipment=rec.get("equipment"),
            level=rec.get("level"),
            category=rec.get("category"),
            primary_muscles=primary,
            secondary_muscles=rec.get("secondaryMuscles") or [],
            instructions=rec.get("instructions") or [],
            images=rec.get("images") or [],
        )
        row = existing.get(rec["id"])
        if row is None:
            db.add(Exercise(source_id=rec["id"], **values))
            added += 1
        else:
            for key, value in values.items():
                setattr(row, key, value)
    db.commit()
    return added
