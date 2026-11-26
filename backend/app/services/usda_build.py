"""Turns raw USDA FoodData Central CSV downloads into one small seed file.

Expected layout (the CSV files may sit in nested folders; they are searched for):
    backend/data/usda_raw/foundation/   (Foundation Foods CSV download)
    backend/data/usda_raw/sr_legacy/    (SR Legacy CSV download)
Each needs: food.csv, nutrient.csv, food_nutrient.csv.

USDA data is public domain (CC0). They ask that you credit USDA FoodData Central as the source.
"""
import csv
import json
from pathlib import Path

from app.services.food_import import macros_look_valid

# nutrient_nbr values (stable across USDA datasets), in order of preference.
FIELD_NBRS = {
    "calories": ["208", "958", "957"],   # Energy kcal; Atwater specific / general factor as fallbacks
    "protein_g": ["203"],
    "fat_g": ["204"],
    "carbs_g": ["205", "205.2"],         # by difference; by summation (fallback, may not exist)
}
# (subfolder, data_type value in food.csv, source label stored in the database)
DATASETS = [
    ("foundation", "foundation_food", "usda_foundation"),
    ("sr_legacy", "sr_legacy_food", "usda_sr_legacy"),
]


def _norm_nbr(value: str) -> str:
    try:
        return f"{float(value):g}"
    except ValueError:
        return value.strip()


def _find(folder: Path, name: str) -> Path:
    hits = sorted(folder.rglob(name))
    if not hits:
        raise FileNotFoundError(f"{name} not found anywhere under {folder}")
    return hits[0]


def _rows(path: Path, required: set[str]):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle)
        missing = required - set(reader.fieldnames or [])
        if missing:
            raise ValueError(f"{path.name}: missing column(s) {sorted(missing)}; file has {reader.fieldnames}")
        yield from reader


def build_dataset(folder: Path, data_type: str, source: str) -> tuple[list[dict], dict]:
    nbrs = {n: (field, rank) for field, ns in FIELD_NBRS.items() for rank, n in enumerate(ns)}
    id_to_field: dict[str, tuple[str, int]] = {}
    for row in _rows(_find(folder, "nutrient.csv"), {"id", "nutrient_nbr"}):
        hit = nbrs.get(_norm_nbr(row["nutrient_nbr"]))
        if hit:
            id_to_field[row["id"].strip()] = hit

    names: dict[str, str] = {}
    for row in _rows(_find(folder, "food.csv"), {"fdc_id", "data_type", "description"}):
        if row["data_type"].strip() == data_type:
            names[row["fdc_id"].strip()] = row["description"].strip()

    best: dict[str, dict[str, tuple[int, float]]] = {}
    for row in _rows(_find(folder, "food_nutrient.csv"), {"fdc_id", "nutrient_id", "amount"}):
        fdc_id = row["fdc_id"].strip()
        hit = id_to_field.get(row["nutrient_id"].strip())
        if hit is None or fdc_id not in names or not row["amount"].strip():
            continue
        field, rank = hit
        current = best.setdefault(fdc_id, {}).get(field)
        if current is None or rank < current[0]:
            best[fdc_id][field] = (rank, float(row["amount"]))

    stats = {"foods_in_dataset": len(names), "kept": 0, "skipped_missing_values": 0, "skipped_implausible": 0}
    foods = []
    for fdc_id, name in names.items():
        values = best.get(fdc_id, {})
        if any(field not in values for field in FIELD_NBRS):
            stats["skipped_missing_values"] += 1
            continue
        nums = {field: round(values[field][1], 1) for field in FIELD_NBRS}
        if macros_look_valid(nums["calories"], nums["protein_g"], nums["carbs_g"], nums["fat_g"]):
            stats["skipped_implausible"] += 1
            continue
        foods.append({"source_id": f"usda:{fdc_id}", "source": source, "name": name, **nums})
        stats["kept"] += 1
    return foods, stats


def build_seed(raw_dir: Path, out_path: Path) -> dict:
    summary: dict = {"datasets": {}, "duplicates_dropped": 0}
    seen: set[str] = set()
    all_foods: list[dict] = []
    for subfolder, data_type, source in DATASETS:
        folder = raw_dir / subfolder
        if not folder.exists():
            summary["datasets"][subfolder] = "folder not found, skipped"
            continue
        foods, stats = build_dataset(folder, data_type, source)
        summary["datasets"][subfolder] = stats
        for food in foods:  # Foundation is processed first, so it wins over SR Legacy duplicates
            key = food["name"].lower()
            if key in seen:
                summary["duplicates_dropped"] += 1
                continue
            seen.add(key)
            all_foods.append(food)
    if not all_foods:
        raise RuntimeError("No foods were built. Check the folder names and that the CSV files are inside.")
    out_path.write_text(json.dumps(all_foods, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    summary["total_foods"] = len(all_foods)
    summary["samples"] = all_foods[:5]
    return summary
