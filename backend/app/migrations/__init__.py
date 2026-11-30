"""Versioned SQLite initialization. Version zero covers the two pre-migration releases."""
import sqlite3
from contextlib import closing
from datetime import datetime, timezone
from functools import lru_cache
from pathlib import Path

from app.sqlite_backup import copy_database

VERSION = 1


def catalog(db):
    rows = db.execute(
        "SELECT name, sql FROM sqlite_master WHERE name NOT GLOB 'sqlite_*' ORDER BY name"
    )
    return {name: " ".join(sql.split()) for name, sql in rows}


@lru_cache
def reference_schema(name):
    with closing(sqlite3.connect(":memory:")) as db:
        db.executescript(Path(__file__).with_name(name + ".sql").read_text(encoding="utf-8"))
        return catalog(db)


def database_state(db):
    version = db.execute("PRAGMA user_version").fetchone()[0]
    if version not in (0, VERSION):
        raise ValueError(f"Unsupported SQLite schema version {version}.")
    layout = catalog(db)
    if layout == reference_schema("v1"):
        return "current" if version == VERSION else "unversioned"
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


def initialize_database(engine):
    if engine.dialect.name != "sqlite":
        from app import models
        models.Base.metadata.create_all(engine)
        return

    with closing(engine.raw_connection()) as connection:
        db = connection.driver_connection
        foreign_keys = db.execute("PRAGMA foreign_keys").fetchone()[0]
        db.execute("PRAGMA foreign_keys=OFF")
        try:
            # Explicit transaction keeps SQLite DDL and the version stamp atomic.
            db.execute("BEGIN IMMEDIATE")
            state = database_state(db)
            if state in ("legacy", "unversioned"):
                path = db.execute("PRAGMA database_list").fetchone()[2]
                if path:
                    source = Path(path)
                    timestamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
                    copy_database(source, source.with_name(f"{source.name}.pre-v1-{timestamp}.db"))
            if state == "empty":
                schema = reference_schema("v1")
                for sql in sorted(schema.values(), key=lambda s: not s.startswith("CREATE TABLE")):
                    db.execute(sql)
            elif state == "legacy":
                upgrade_legacy(db)
            if state != "current":
                if db.execute("PRAGMA foreign_key_check").fetchone():
                    raise ValueError("Broken database relationships. Inspect a backup before upgrading.")
                db.execute(f"PRAGMA user_version={VERSION}")
            db.commit()
        except BaseException:
            db.rollback()
            raise
        finally:
            db.execute(f"PRAGMA foreign_keys={foreign_keys}")
