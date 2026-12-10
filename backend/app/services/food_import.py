"""Loads foods into the foods table from two places:

1. backend/data/foods_seed.json   built from USDA FoodData Central (CC0) by scripts/build_foods_seed.py
2. backend/data/custom_foods.csv  foods written by the team (local dishes, for example)

Re-running is safe: existing rows (same source_id) are updated, not duplicated.
"""
import csv
import json
import re
from pathlib import Path

from sqlalchemy import select, update
from sqlalchemy.orm import Session

from app.models import Food
from app.services.catalog_ar import FOODS_AR

DATA_DIR = Path(__file__).resolve().parents[2] / "data"
SEED_FILE = DATA_DIR / "foods_seed.json"
CUSTOM_FILE = DATA_DIR / "custom_foods.csv"
USDA_SOURCES = ("usda_foundation", "usda_sr_legacy")


def sync_food_translations(db: Session) -> int:
    """Refresh Arabic names on existing shared USDA rows without reimporting their data."""
    catalog_rows = db.execute(
        select(Food.id, Food.source_id, Food.name_ar).where(
            Food.source.in_(USDA_SOURCES),
            Food.owner_user_id.is_(None),
        )
    )
    updates = [
        {"id": food_id, "name_ar": translated}
        for food_id, source_id, current_name in catalog_rows
        if (translated := FOODS_AR.get(source_id)) and translated != current_name
    ]
    if updates:
        db.execute(update(Food), updates)
        db.commit()
    return len(updates)


def macros_look_valid(calories: float, protein_g: float, carbs_g: float, fat_g: float) -> str | None:
    """Returns a problem description, or None when the numbers are plausible (per 100 g)."""
    if not (0 <= calories <= 900):
        return f"calories {calories} must be between 0 and 900 per 100 g"
    for label, value in (("protein_g", protein_g), ("carbs_g", carbs_g), ("fat_g", fat_g)):
        if not (0 <= value <= 100):
            return f"{label} {value} must be between 0 and 100 per 100 g"
    if protein_g + carbs_g + fat_g > 100.5:
        return "protein + carbs + fat adds up to more than 100 g per 100 g"
    return None


def _slug(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def _number(raw: str | None) -> float | None:
    if raw is None or not raw.strip():
        return None
    return float(raw.strip().replace(",", "."))  # accepts 12,5 as well as 12.5


def import_foods(db: Session, seed_path: Path = SEED_FILE, custom_path: Path = CUSTOM_FILE) -> dict:
    report: dict = {"added": 0, "updated": 0, "skipped": []}
    existing = {f.source_id: f for f in db.scalars(select(Food).where(Food.source_id.is_not(None)))}

    def upsert(source_id, source, name, name_ar, calories, protein_g, carbs_g, fat_g) -> None:
        values = dict(source=source, name=name, name_ar=name_ar, calories=calories,
                      protein_g=protein_g, carbs_g=carbs_g, fat_g=fat_g)
        row = existing.get(source_id)
        if row is None:
            row = Food(source_id=source_id, **values)
            db.add(row)
            existing[source_id] = row
            report["added"] += 1
        else:
            if source.startswith("usda_") and name_ar is None:
                values.pop("name_ar")
            for key, value in values.items():
                setattr(row, key, value)
            report["updated"] += 1

    if seed_path.exists():
        for rec in json.loads(seed_path.read_text(encoding="utf-8")):
            upsert(rec["source_id"], rec["source"], rec["name"], FOODS_AR.get(rec["source_id"]),
                   rec["calories"], rec["protein_g"], rec["carbs_g"], rec["fat_g"])

    if custom_path.exists():
        # utf-8-sig so a CSV saved by Excel (with a BOM) and Arabic text both read correctly
        with custom_path.open(encoding="utf-8-sig", newline="") as handle:
            for row in csv.DictReader(handle):
                name = (row.get("name") or "").strip()
                if not name:
                    continue
                try:
                    numbers = [_number(row.get(k)) for k in ("calories", "protein_g", "carbs_g", "fat_g")]
                except ValueError:
                    report["skipped"].append(f"{name}: a nutrition value is not a number")
                    continue
                if any(n is None for n in numbers):
                    report["skipped"].append(f"{name}: no nutrition values yet")
                    continue
                problem = macros_look_valid(*numbers)
                if problem:
                    report["skipped"].append(f"{name}: {problem}")
                    continue
                name_ar = (row.get("name_ar") or "").strip() or None
                upsert(f"custom:{_slug(name)}", "custom", name, name_ar, *numbers)

    db.commit()
    return report
