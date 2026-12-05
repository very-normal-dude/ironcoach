"""Versioned SQLite initialization. Version zero covers the two pre-migration releases."""
import sqlite3
from contextlib import closing
from datetime import datetime, timezone
from functools import lru_cache
from pathlib import Path

from app.sqlite_backup import copy_database

VERSION = 8

NUTRITION_TABLES = ("bodyweight_measurements", "bodyweight_imports", "nutrition_day_confirmations")

COACH_TABLES = (
    "chat_conversations", "chat_messages", "daily_recommendations",
    "ix_chat_conversations_user_activity", "ix_chat_messages_conversation_id_id",
)


def catalog(db):
    rows = db.execute(
        "SELECT name, sql FROM sqlite_master WHERE name NOT GLOB 'sqlite_*' ORDER BY name"
    )
    return {name: " ".join(sql.split()) for name, sql in rows}


@lru_cache
def reference_schema(name):
    with closing(sqlite3.connect(":memory:")) as db:
        if name in ("v7", "v8"):
            for version in range(6, int(name[1:]) + 1):
                db.executescript(Path(__file__).with_name(f"v{version}.sql").read_text(encoding="utf-8"))
        else:
            db.executescript(Path(__file__).with_name(name + ".sql").read_text(encoding="utf-8"))
        return catalog(db)


def database_state(db):
    version = db.execute("PRAGMA user_version").fetchone()[0]
    if version not in (0, 1, 2, 3, 4, 5, 6, 7, VERSION):
        raise ValueError(f"Unsupported SQLite schema version {version}.")
    layout = catalog(db)
    if layout == reference_schema("v8") and version in (0, VERSION):
        return "current" if version == VERSION else "unversioned_v8"
    if layout == reference_schema("v7") and version in (0, 7):
        return "v7" if version == 7 else "unversioned_v7"
    if layout == reference_schema("v6") and version in (0, 6):
        return "v6" if version == 6 else "unversioned_v6"
    if layout == reference_schema("v5") and version in (0, 5):
        return "v5" if version == 5 else "unversioned_v5"
    if layout == reference_schema("v4") and version in (0, 4):
        return "v4" if version == 4 else "unversioned_v4"
    if layout == reference_schema("v3") and version in (0, 3):
        return "v3" if version == 3 else "unversioned_v3"
    if layout == reference_schema("v2") and version in (0, 2):
        return "v2" if version == 2 else "unversioned_v2"
    if layout == reference_schema("v1") and version in (0, 1):
        return "v1" if version == 1 else "unversioned_v1"
    if version == 0 and not layout:
        return "empty"
    if version == 0 and layout == reference_schema("legacy"):
        return "legacy"
    raise ValueError("Unrecognized IronCoach schema. Preserve the file and inspect a backup.")


def upgrade_legacy(db):
    # Only these tables changed between efda0d4 and 4100528. The catalog check
    # guarantees that their original columns, indexes and constraints are known.
    new_layout = reference_schema("v1")
    additions = {
        "exercises": {"primary_muscles": "'[]'", "secondary_muscles": "'[]'",
                      "instructions": "'[]'", "images": "'[]'"},
        "foods": {"source": "'custom'"},
        "meal_logs": {},
        "workout_sets": {"is_pr": "0"},
    }
    for table, defaults in additions.items():
        original = [r[1] for r in db.execute(f"PRAGMA table_info({table})")]
        db.execute(f"CREATE TEMP TABLE saved_rows AS SELECT * FROM main.{table}")
        db.execute(f"DROP TABLE main.{table}")
        db.execute(new_layout[table])
        columns = ", ".join([*original, *defaults])
        values = ", ".join([*original, *defaults.values()])
        db.execute(f"INSERT INTO {table} ({columns}) SELECT {values} FROM temp.saved_rows")
        db.execute("DROP TABLE temp.saved_rows")
    existing = catalog(db)
    for name, sql in new_layout.items():
        if name not in existing:
            db.execute(sql)


def upgrade_v1(db):
    for column in ("rir INTEGER", "set_type VARCHAR(20)", "technique_ok BOOLEAN", "pain_reported BOOLEAN"):
        db.execute(f"ALTER TABLE workout_sets ADD COLUMN {column}")


def upgrade_v2(db):
    schema = reference_schema("v3")
    db.execute(schema["training_recommendations"])
    db.execute(schema["ix_training_recommendations_user_id"])


AUTH_VERSION_COLUMN = "auth_version INTEGER DEFAULT '0' NOT NULL"


def upgrade_v3(db):
    schema = reference_schema("v4")
    db.execute(f"ALTER TABLE users ADD COLUMN {AUTH_VERSION_COLUMN}")
    for name in ("password_reset_codes", "password_reset_limits", "ix_password_reset_limits_expires_at"):
        db.execute(schema[name])


def upgrade_v4(db):
    schema = reference_schema("v5")
    for name in COACH_TABLES:
        db.execute(schema[name])


DISPLAY_NAME_COLUMN = "display_name VARCHAR(100)"


def upgrade_v5(db):
    db.execute(f"ALTER TABLE users ADD COLUMN {DISPLAY_NAME_COLUMN}")


WATER_GOAL_COLUMN = "water_goal_ml INTEGER DEFAULT '2000' NOT NULL"


def upgrade_v6(db):
    db.execute(f"ALTER TABLE users ADD COLUMN {WATER_GOAL_COLUMN}")
    schema = reference_schema("v7")
    for name in ("water_entries", "ix_water_entries_user_date"):
        db.execute(schema[name])


def upgrade_v7(db):
    schema = reference_schema("v8")
    for name in NUTRITION_TABLES:
        db.execute(schema[name])


def initialize_database(engine):
    if engine.dialect.name != "sqlite":
        from app import models
        from sqlalchemy import text

        with engine.begin() as connection:
            connection.execute(text(f"ALTER TABLE IF EXISTS users ADD COLUMN IF NOT EXISTS {AUTH_VERSION_COLUMN}"))
            connection.execute(text(f"ALTER TABLE IF EXISTS users ADD COLUMN IF NOT EXISTS {DISPLAY_NAME_COLUMN}"))
            connection.execute(text(f"ALTER TABLE IF EXISTS users ADD COLUMN IF NOT EXISTS {WATER_GOAL_COLUMN}"))
            models.Base.metadata.create_all(connection)
        return

    with closing(engine.raw_connection()) as connection:
        db = connection.driver_connection
        foreign_keys = db.execute("PRAGMA foreign_keys").fetchone()[0]
        db.execute("PRAGMA foreign_keys=OFF")
        try:
            # Explicit transaction keeps SQLite DDL and the version stamp atomic.
            db.execute("BEGIN IMMEDIATE")
            state = database_state(db)
            if state not in ("empty", "current"):
                path = db.execute("PRAGMA database_list").fetchone()[2]
                if path:
                    source = Path(path)
                    timestamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
                    old_version = state.removeprefix("unversioned_")
                    target = {"legacy": 1, "v1": 2, "v2": 3, "v3": 4, "v4": 5, "v5": 6, "v6": 7, "v7": 8, "v8": 8}[old_version]
                    copy_database(source, source.with_name(f"{source.name}.pre-v{target}-{timestamp}.db"))
            if state == "empty":
                schema = reference_schema("v8")
                for sql in sorted(schema.values(), key=lambda s: not s.startswith("CREATE TABLE")):
                    db.execute(sql)
            elif state == "legacy":
                upgrade_legacy(db)
            if state in ("legacy", "v1", "unversioned_v1"):
                upgrade_v1(db)
            if state in ("legacy", "v1", "unversioned_v1", "v2", "unversioned_v2"):
                upgrade_v2(db)
            if state in ("legacy", "v1", "unversioned_v1", "v2", "unversioned_v2", "v3", "unversioned_v3"):
                upgrade_v3(db)
            if state in ("legacy", "v1", "unversioned_v1", "v2", "unversioned_v2", "v3", "unversioned_v3", "v4", "unversioned_v4"):
                upgrade_v4(db)
            if state not in ("empty", "current", "v6", "unversioned_v6", "v7", "unversioned_v7", "unversioned_v8"):
                upgrade_v5(db)
            if state not in ("empty", "current", "v7", "unversioned_v7", "unversioned_v8"):
                upgrade_v6(db)
            if state not in ("empty", "current", "unversioned_v8"):
                upgrade_v7(db)
            if state != "current":
                if catalog(db) != reference_schema("v8"):
                    raise ValueError("Unexpected upgraded schema")
                if db.execute("PRAGMA foreign_key_check").fetchone():
                    raise ValueError("Broken database relationships. Inspect a backup before upgrading.")
                db.execute(f"PRAGMA user_version={VERSION}")
            db.commit()
        except BaseException:
            db.rollback()
            raise
        finally:
            db.execute(f"PRAGMA foreign_keys={foreign_keys}")
