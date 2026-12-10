"""Audit the bundled Arabic translation files against their source records."""
import csv
import json
import re
from pathlib import Path

DATA = Path(__file__).resolve().parents[1] / "data"


def read_json(name):
    return json.loads((DATA / name).read_text(encoding="utf-8"))


def is_arabic(text):
    return isinstance(text, str) and bool(re.search(r"[\u0621-\u064A]", text))


def is_localized(text):
    return is_arabic(text) and not re.search(r"[A-Za-z\uFFFD]", text)


def test_bundled_translation_integrity():
    foods = read_json("foods_seed.json")
    food_ids = {row["source_id"] for row in foods}
    food_ar = read_json("foods_ar.json")
    assert len(food_ids) == len(foods)
    assert food_ar.keys() == food_ids
    assert all(is_localized(name) and len(name) <= 250 for name in food_ar.values())

    exercises = read_json("free_exercise_db.json")
    source = {row["id"]: row for row in exercises}
    exercise_ar = read_json("exercises_ar.json")
    assert len(source) == len(exercises)
    assert exercise_ar.keys() == source.keys()
    for upstream_id, translation in exercise_ar.items():
        assert is_localized(translation["name"]), upstream_id
        for original, localized in zip(
            source[upstream_id]["instructions"], translation["instructions"], strict=True
        ):
            if original.strip():
                assert is_localized(localized), (upstream_id, original)
            else:
                assert localized == "", upstream_id

    with (DATA / "custom_foods.csv").open(encoding="utf-8-sig", newline="") as handle:
        custom = list(csv.DictReader(handle))
    importable = [row for row in custom if all(row[k] for k in ("calories", "protein_g", "carbs_g", "fat_g"))]
    print(f"USDA names: {len(food_ar)}/{len(foods)}")
    print(f"Team CSV names: {sum(is_arabic(row['name_ar']) for row in custom)}/{len(custom)} "
          f"({len(importable)} rows have nutrition fields)")
    print(f"Exercise names: {len(exercise_ar)}/{len(exercises)}")
    print(f"Exercise steps: {sum(bool(step.strip()) for row in exercise_ar.values() for step in row['instructions'])}/"
          f"{sum(bool(step.strip()) for row in exercises for step in row['instructions'])}")
