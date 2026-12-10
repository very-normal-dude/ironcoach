import csv
import json

from sqlalchemy import create_engine, select
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import models
from app.database import Base
from app.services.food_import import import_foods, macros_look_valid
from app.services.usda_build import build_seed


def write_csv(path, header, rows):
    """Uses the csv module so names containing commas are quoted, exactly like real USDA files."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle)
        writer.writerow(header)
        writer.writerows(rows)


def make_usda_folder(folder, foods, amounts, data_type):
    """Writes the three USDA CSV files in USDA's column layout (extra columns included)."""
    write_csv(folder / "nutrient.csv", ["id", "name", "unit_name", "nutrient_nbr", "rank"], [
        (1008, "Energy", "KCAL", 208, 300), (2048, "Energy (Atwater Specific Factors)", "KCAL", 958, 300),
        (1062, "Energy", "kJ", 268, 400), (1003, "Protein", "G", 203, 600),
        (1004, "Total lipid (fat)", "G", 204, 800), (1005, "Carbohydrate, by difference", "G", 205, 1110),
    ])
    write_csv(folder / "nested" / "food.csv",   # nested on purpose: the builder searches subfolders
              ["fdc_id", "data_type", "description", "food_category_id", "publication_date"],
              [(fid, dt, desc, 1, "2024-01-01") for fid, dt, desc in foods])
    write_csv(folder / "food_nutrient.csv", ["id", "fdc_id", "nutrient_id", "amount", "data_points"],
              [(i, fid, nid, amt, 1) for i, (fid, nid, amt) in enumerate(amounts, start=1)])


def build_fake_download(tmp_path):
    raw = tmp_path / "usda_raw"
    make_usda_folder(raw / "foundation", [
        (100, "foundation_food", "Chicken, breast, roasted"),
        (101, "sub_sample_food", "Should be ignored"),
        (102, "foundation_food", "Rice, white, cooked"),
        (103, "foundation_food", "Missing carbs food"),
    ], [
        (100, 1008, 165), (100, 1003, 31), (100, 1004, 3.6), (100, 1005, 0),
        (101, 1008, 50), (101, 1003, 1), (101, 1004, 1), (101, 1005, 1),
        (102, 2048, 130), (102, 1062, 544), (102, 1003, 2.7), (102, 1004, 0.3), (102, 1005, 28),  # kcal only via fallback
        (103, 1008, 90), (103, 1003, 5), (103, 1004, 1),
    ], "foundation_food")
    make_usda_folder(raw / "sr_legacy", [
        (200, "sr_legacy_food", "Rice, white, cooked"),   # duplicate name: Foundation wins
        (201, "sr_legacy_food", "Banana, raw"),
        (202, "sr_legacy_food", "Impossible food"),
    ], [
        (200, 1008, 131), (200, 1003, 2.8), (200, 1004, 0.4), (200, 1005, 28.2),
        (201, 1008, 89), (201, 1003, 1.1), (201, 1004, 0.3), (201, 1005, 22.8),
        (202, 1008, 100), (202, 1003, 80), (202, 1004, 50), (202, 1005, 40),
    ], "sr_legacy_food")
    return raw


def test_build_seed_from_usda_layout(tmp_path):
    raw = build_fake_download(tmp_path)
    out = tmp_path / "foods_seed.json"
    summary = build_seed(raw, out)

    foods = {f["name"]: f for f in json.loads(out.read_text(encoding="utf-8"))}
    assert set(foods) == {"Chicken, breast, roasted", "Rice, white, cooked", "Banana, raw"}
    assert foods["Rice, white, cooked"]["source"] == "usda_foundation"      # Foundation beats SR Legacy
    assert foods["Rice, white, cooked"]["calories"] == 130.0                # via the 958 fallback, not kJ
    assert foods["Chicken, breast, roasted"]["source_id"] == "usda:100"
    assert summary["datasets"]["foundation"]["skipped_missing_values"] == 1
    assert summary["datasets"]["sr_legacy"]["skipped_implausible"] == 1
    assert summary["duplicates_dropped"] == 1 and summary["total_foods"] == 3


def test_build_seed_explains_missing_files(tmp_path):
    import pytest

    with pytest.raises(RuntimeError):
        build_seed(tmp_path, tmp_path / "out.json")  # no dataset folders at all


def test_import_foods_seed_and_custom_csv(tmp_path):
    seed = tmp_path / "seed.json"
    seed.write_text(json.dumps([{"source_id": "usda:1", "source": "usda_sr_legacy",
                                 "name": "Banana, raw", "calories": 89, "protein_g": 1.1,
                                 "carbs_g": 22.8, "fat_g": 0.3}]), encoding="utf-8")
    custom = tmp_path / "custom.csv"
    custom.write_text(
        "name,name_ar,calories,protein_g,carbs_g,fat_g,notes\n"
        "Hummus,حمص,166,"+"7.9,14.3,9.6,ok\n"
        "Falafel,فلافل,,,,,\n"                      # no values yet -> skipped
        "Typo food,,100,50,50,50,\n"                # macros add up to 150 -> skipped
        "Comma decimals,,120,"+'"5,5",10,3'+",\n",  # 5,5 is read as 5.5
        encoding="utf-8-sig",
    )
    engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    Base.metadata.create_all(bind=engine)
    with sessionmaker(bind=engine)() as db:
        report = import_foods(db, seed, custom)
        assert report["added"] == 3 and report["updated"] == 0
        assert sorted(s.split(":")[0] for s in report["skipped"]) == ["Falafel", "Typo food"]
        hummus = db.scalar(select(models.Food).where(models.Food.name == "Hummus"))
        assert hummus.name_ar == "حمص" and hummus.source == "custom" and hummus.source_id == "custom:hummus"
        assert db.scalar(select(models.Food).where(models.Food.name == "Comma decimals")).protein_g == 5.5

        again = import_foods(db, seed, custom)                       # safe to re-run
        assert again["added"] == 0 and again["updated"] == 3


def test_macro_sanity_check():
    assert macros_look_valid(165, 31, 0, 3.6) is None
    assert macros_look_valid(1000, 1, 1, 1) is not None
    assert macros_look_valid(100, 60, 60, 10) is not None


def test_import_foods_with_missing_files_does_nothing(tmp_path):
    engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    Base.metadata.create_all(bind=engine)
    with sessionmaker(bind=engine)() as db:
        report = import_foods(db, tmp_path / "no_seed.json", tmp_path / "no_custom.csv")
    assert report == {"added": 0, "updated": 0, "skipped": []}


def test_startup_seeds_empty_catalog_and_backfills_existing_foods(monkeypatch):
    from app import main

    engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    Base.metadata.create_all(bind=engine)
    monkeypatch.setattr(main, "SessionLocal", sessionmaker(bind=engine))
    calls = []
    monkeypatch.setattr(main, "import_foods", lambda db: calls.append("import"))  # never reads the real files
    monkeypatch.setattr(main, "sync_food_translations", lambda db: calls.append("translate"))

    main.seed_foods()
    assert calls == ["import"]                                   # empty table: seeds

    with main.SessionLocal() as db:
        db.add(models.Food(name="Egg", calories=143, protein_g=12.6, carbs_g=0.7, fat_g=9.5, source="custom"))
        db.commit()
    main.seed_foods()
    assert calls == ["import", "translate"]

def test_arabic_food_reimport_preserves_food_and_user_records(tmp_path, monkeypatch):
    from app.services import food_import

    seed = tmp_path / "seed.json"
    seed.write_text(json.dumps([{"source_id": "usda:example", "source": "usda_foundation",
                                 "name": "Egg, raw", "calories": 143, "protein_g": 12.6,
                                 "carbs_g": 0.7, "fat_g": 9.5}]), encoding="utf-8")
    engine = create_engine("sqlite://")
    Base.metadata.create_all(bind=engine)
    with sessionmaker(bind=engine)() as db:
        import_foods(db, seed, tmp_path / "missing.csv")
        food = db.scalar(select(models.Food))
        user = models.User(email="example@example.test", password_hash="test")
        db.add(user)
        db.flush()
        private = models.Food(name="My breakfast", source="user", owner_user_id=user.id,
                              calories=200, protein_g=10, carbs_g=22, fat_g=8)
        db.add_all([private, models.MealLog(user_id=user.id, food_id=food.id, quantity_g=150)])
        db.commit()
        food_id = food.id

        monkeypatch.setattr(food_import, "FOODS_AR", {"usda:example": "بيض نيئ"})
        assert import_foods(db, seed, tmp_path / "missing.csv")["updated"] == 1
        assert (food.id, food.name, food.calories, food.protein_g, food.carbs_g, food.fat_g) == (
            food_id, "Egg, raw", 143, 12.6, 0.7, 9.5)
        assert food.name_ar == "بيض نيئ"
        meal = db.scalar(select(models.MealLog))
        assert (meal.food_id, meal.quantity_g) == (food_id, 150)
        assert private.name == "My breakfast" and private.name_ar is None


def test_backfill_only_refreshes_translations_of_known_shared_usda_foods(monkeypatch):
    from app.services import food_import

    monkeypatch.setattr(food_import, "FOODS_AR", {"usda:example": "بيض نيئ"})
    engine = create_engine("sqlite://")
    Base.metadata.create_all(bind=engine)
    with sessionmaker(bind=engine)() as db:
        eggs = models.Food(
            name="Egg, raw", source="usda_foundation", source_id="usda:example",
            calories=143, protein_g=12.6, carbs_g=0.7, fat_g=9.5,
        )
        custom = models.Food(
            name="Team eggs", source="custom", source_id="custom:eggs", name_ar="بيض منزلي",
            calories=170, protein_g=10, carbs_g=1, fat_g=14,
        )
        user = models.User(email="example@example.test", password_hash="test")
        db.add_all([eggs, custom, user])
        db.flush()
        food_id = eggs.id
        meal = models.MealLog(user_id=user.id, food_id=food_id, quantity_g=150)
        db.add(meal)
        db.commit()

        assert food_import.sync_food_translations(db) == 1
        assert eggs.name_ar == "بيض نيئ"
        assert (eggs.id, eggs.name, eggs.calories, eggs.protein_g, eggs.carbs_g, eggs.fat_g) == (
            food_id, "Egg, raw", 143, 12.6, 0.7, 9.5,
        )
        assert meal.food_id == food_id and meal.quantity_g == 150
        assert custom.name_ar == "بيض منزلي"
        assert food_import.sync_food_translations(db) == 0
