import sqlite3
import subprocess
import sys
from contextlib import closing
from pathlib import Path

import pytest
from sqlalchemy import create_engine

from app import models
from app.migrations import VERSION, catalog, database_state, initialize_database, reference_schema
from app.sqlite_backup import copy_database

BACKEND = Path(__file__).resolve().parents[1]


def legacy_database(path):
    with closing(sqlite3.connect(path)) as db:
        db.executescript((BACKEND / "app/migrations/legacy.sql").read_text())
        db.executescript("""
            INSERT INTO users (id,email,password_hash,created_at) VALUES (8,'test@example.org','hash','2025-09-01');
            INSERT INTO exercises VALUES (12,'Bench press','chest');
            INSERT INTO workout_sessions VALUES (15,8,'2025-09-01','first workout');
            INSERT INTO workout_sets VALUES (19,15,12,62.5,5,73);
            INSERT INTO foods VALUES (22,'Rice',130,2.7,28,0.3);
            INSERT INTO meal_logs VALUES (29,8,22,175,'2025-09-01');
        """)


def records(db):
    return list(db.iterdump())


def test_upgrade_retains_records_and_relationships(tmp_path):
    path = tmp_path / "training.db"
    legacy_database(path)
    engine = create_engine(f"sqlite:///{path}")
    with closing(sqlite3.connect(path)) as db:
        before = records(db)
    initialize_database(engine)
    initialize_database(engine)
    snapshot, = tmp_path.glob("*.pre-v1-*.db")
    with closing(sqlite3.connect(snapshot)) as db:
        assert records(db) == before
        assert database_state(db) == "legacy"
    with closing(sqlite3.connect(path)) as db:
        assert database_state(db) == "current"
        assert db.execute("SELECT display_name FROM users WHERE id=8").fetchone() == (None,)
        assert db.execute("PRAGMA foreign_key_check").fetchall() == []
        assert db.execute("""
            SELECT u.id,u.email,u.password_hash,w.id,w.notes,s.id,s.weight_kg,s.reps,
                   s.estimated_1rm_kg,s.is_pr,e.id,e.name,e.instructions
            FROM workout_sets s JOIN workout_sessions w ON w.id=s.session_id
            JOIN users u ON u.id=w.user_id JOIN exercises e ON e.id=s.exercise_id
        """).fetchall() == [(8, "test@example.org", "hash", 15, "first workout",
                             19, 62.5, 5, 73, 0, 12, "Bench press", "[]")]
        assert db.execute("""
            SELECT m.id,m.user_id,m.date,m.quantity_g,f.id,f.name,f.source,f.calories
            FROM meal_logs m JOIN foods f ON f.id=m.food_id
        """).fetchall() == [(29, 8, "2025-09-01", 175, 22, "Rice", "custom", 130)]


def test_unversioned_current_schema_is_adopted(tmp_path):
    path = tmp_path / "recent.db"
    engine = create_engine(f"sqlite:///{path}")
    models.Base.metadata.create_all(engine)
    with closing(sqlite3.connect(path)) as db:
        assert catalog(db) == reference_schema(f"v{VERSION}")
        db.execute("INSERT INTO users(id,email,password_hash,created_at) VALUES (7,'x','hash','2025-01-01')")
        db.commit()
        before = records(db)
    initialize_database(engine)
    with closing(sqlite3.connect(path)) as db:
        assert records(db) == before
        assert database_state(db) == "current"


def test_fresh_database(tmp_path):
    path = tmp_path / "new.db"
    initialize_database(create_engine(f"sqlite:///{path}"))
    with closing(sqlite3.connect(path)) as db:
        assert database_state(db) == "current"
    assert not list(tmp_path.glob("*.pre-v1-*.db"))


@pytest.mark.parametrize("change", [
    "ALTER TABLE foods ADD COLUMN private_note TEXT",
    "PRAGMA user_version=20",
    "UPDATE meal_logs SET food_id=999",
], ids=["unknown-layout", "newer-version", "rollback-after-broken-reference"])
def test_failed_upgrade_keeps_original(tmp_path, change):
    path = tmp_path / "original.db"
    legacy_database(path)
    with closing(sqlite3.connect(path)) as db:
        db.execute(change)
        db.commit()
        before = records(db)
        version = db.execute("PRAGMA user_version").fetchone()
    with pytest.raises(ValueError):
        initialize_database(create_engine(f"sqlite:///{path}"))
    with closing(sqlite3.connect(path)) as db:
        assert records(db) == before
        assert db.execute("PRAGMA user_version").fetchone() == version


def test_backup_restore_round_trip_includes_wal(tmp_path):
    source, backup, restored = (tmp_path / name for name in ("source.db", "backup.db", "restored.db"))
    legacy_database(source)
    cli = [sys.executable, str(BACKEND / "scripts/db_maintenance.py")]
    with closing(sqlite3.connect(source)) as db:
        db.execute("PRAGMA journal_mode=WAL")
        db.execute("UPDATE meal_logs SET quantity_g=201")
        db.commit()
        subprocess.run([*cli, "backup", source, backup], check=True)
        db.execute("UPDATE meal_logs SET quantity_g=100")
        db.commit()
        subprocess.run([*cli, "restore", backup, restored], check=True)
        assert db.execute("SELECT quantity_g FROM meal_logs").fetchone() == (100,)
    with closing(sqlite3.connect(restored)) as db:
        assert db.execute("SELECT quantity_g FROM meal_logs").fetchone() == (201,)
        assert database_state(db) == "legacy"
    with pytest.raises(FileExistsError):
        copy_database(backup, source)


def test_bad_backup_does_not_publish_destination(tmp_path):
    damaged = tmp_path / "damaged.db"
    damaged.write_bytes(b"not sqlite")
    with pytest.raises(sqlite3.DatabaseError):
        copy_database(damaged, tmp_path / "new.db")
    assert not (tmp_path / "new.db").exists()


def test_backup_failure_prevents_upgrade(tmp_path, monkeypatch):
    path = tmp_path / "legacy.db"
    legacy_database(path)

    def fail_snapshot(*args):
        raise OSError("Snapshot unavailable")

    monkeypatch.setattr("app.migrations.copy_database", fail_snapshot)
    with pytest.raises(OSError, match="Snapshot unavailable"):
        initialize_database(create_engine(f"sqlite:///{path}"))
    with closing(sqlite3.connect(path)) as db:
        assert database_state(db) == "legacy"
        assert db.execute("SELECT quantity_g FROM meal_logs").fetchone() == (175,)


def test_startup_preserves_existing_workout_and_meal(tmp_path, monkeypatch):
    from fastapi.testclient import TestClient
    from sqlalchemy.orm import sessionmaker
    from app import main

    path = tmp_path / "startup.db"
    legacy_database(path)
    engine = create_engine(f"sqlite:///{path}")
    monkeypatch.setattr(main, "engine", engine)
    monkeypatch.setattr(main, "SessionLocal", sessionmaker(engine))
    with TestClient(main.app) as client:
        assert client.get("/health").status_code == 200
    with closing(sqlite3.connect(path)) as db:
        assert database_state(db) == "current"
        assert db.execute("SELECT exercise_id FROM workout_sets WHERE id=19").fetchone() == (12,)
        assert db.execute("SELECT food_id FROM meal_logs WHERE id=29").fetchone() == (22,)


def test_v1_to_v2_preserves_sets(tmp_path):
    path = tmp_path / "v1.db"
    with closing(sqlite3.connect(path)) as db:
        db.executescript((BACKEND / "app/migrations/v1.sql").read_text())
        db.executescript("""
            INSERT INTO users(id,email,password_hash,created_at) VALUES (1,'x','hash','2025-01-01');
            INSERT INTO exercises(id,name,muscle_group,primary_muscles,secondary_muscles,instructions,images) VALUES (2,'Bench','chest','[]','[]','[]','[]');
            INSERT INTO workout_sessions(id,user_id,date) VALUES (3,1,'2025-01-01');
            INSERT INTO workout_sets VALUES (4,3,2,60,8,76,0);
            PRAGMA user_version=1;
        """)
        before = records(db)
    engine = create_engine(f"sqlite:///{path}")
    initialize_database(engine)
    initialize_database(engine)
    with closing(sqlite3.connect(path)) as db:
        assert db.execute("PRAGMA user_version").fetchone() == (VERSION,)
        assert db.execute("SELECT * FROM workout_sets").fetchone() == (4,3,2,60,8,76,0,None,None,None,None)
        assert db.execute("PRAGMA foreign_key_check").fetchall() == []
    snapshot, = tmp_path.glob("*.pre-v2-*.db")
    with closing(sqlite3.connect(snapshot)) as db:
        assert records(db) == before



@pytest.mark.parametrize("version", [0, 2])
def test_v2_upgrade_preserves_user_and_training_metadata(tmp_path, version):
    path = tmp_path / 'v2.db'
    with closing(sqlite3.connect(path)) as db:
        db.executescript((BACKEND/'app/migrations/v2.sql').read_text())
        db.executescript(f"""
            INSERT INTO users(id,email,password_hash,created_at) VALUES (1,'x','hash','2025-01-01');
            INSERT INTO exercises(id,name,muscle_group,primary_muscles,secondary_muscles,instructions,images) VALUES (2,'Bench','chest','[]','[]','[]','[]');
            INSERT INTO workout_sessions(id,user_id,date) VALUES (3,1,'2025-01-01');
            INSERT INTO workout_sets VALUES (4,3,2,60,8,76,0,2,'working',1,0);
            PRAGMA user_version={version};
        """)
        before = records(db)
    engine = create_engine(f'sqlite:///{path}')
    initialize_database(engine)
    initialize_database(engine)
    with closing(sqlite3.connect(path)) as db:
        assert db.execute('PRAGMA user_version').fetchone() == (VERSION,)
        assert db.execute("SELECT id,email,password_hash,display_name FROM users").fetchone() == (
            1, "x", "hash", None
        )
        assert db.execute('SELECT * FROM workout_sets').fetchone() == (4,3,2,60,8,76,0,2,'working',1,0)
        assert db.execute('SELECT count(*) FROM training_recommendations').fetchone() == (0,)
        assert db.execute('PRAGMA foreign_key_check').fetchall() == []
        assert catalog(db) == reference_schema(f"v{VERSION}")
    snapshot, = tmp_path.glob('*.pre-v3-*.db')
    with closing(sqlite3.connect(snapshot)) as db:
        assert records(db) == before
        assert db.execute('PRAGMA user_version').fetchone() == (version,)


@pytest.mark.parametrize("version", [0, 4])
def test_v4_upgrade_preserves_existing_data_and_creates_coach_tables(tmp_path, version):
    path = tmp_path / "v4.db"
    with closing(sqlite3.connect(path)) as db:
        db.executescript((BACKEND / "app/migrations/v4.sql").read_text())
        db.executescript(f"""
            INSERT INTO users (id,email,password_hash,created_at,auth_version)
            VALUES (1,'test@example.org','existing-hash','2025-01-01',3);
            INSERT INTO workout_sessions (id,user_id,date) VALUES (2,1,'2025-01-01');
            INSERT INTO password_reset_codes VALUES (1,'digest',200,1);
            PRAGMA user_version={version};
        """)
        before = records(db)
    engine = create_engine(f"sqlite:///{path}")
    initialize_database(engine)
    initialize_database(engine)
    snapshot, = tmp_path.glob("*.pre-v5-*.db")
    with closing(sqlite3.connect(snapshot)) as db:
        assert records(db) == before
        assert db.execute("PRAGMA user_version").fetchone() == (version,)
    with closing(sqlite3.connect(path)) as db:
        assert database_state(db) == "current"
        assert db.execute("SELECT auth_version FROM users").fetchone() == (3,)
        assert db.execute("SELECT user_id FROM workout_sessions").fetchone() == (1,)
        assert db.execute("SELECT digest FROM password_reset_codes").fetchone() == ("digest",)
        for table in ("chat_conversations", "chat_messages", "daily_recommendations"):
            assert db.execute(f"SELECT count(*) FROM {table}").fetchone() == (0,)
        assert db.execute("PRAGMA foreign_key_check").fetchall() == []


def test_v3_to_v4_keeps_existing_users(tmp_path):
    path = tmp_path / "v3.db"
    with closing(sqlite3.connect(path)) as db:
        db.executescript((BACKEND / "app/migrations/v3.sql").read_text())
        db.executescript("""
            INSERT INTO users(id,email,password_hash,created_at)
            VALUES (1,'test@example.org','existing-hash','2025-01-01');
            PRAGMA user_version=3;
        """)
        before = records(db)
    engine = create_engine(f"sqlite:///{path}")
    initialize_database(engine)
    initialize_database(engine)
    with closing(sqlite3.connect(path)) as db:
        assert database_state(db) == "current"
        assert db.execute("SELECT id,email,password_hash,auth_version FROM users").fetchall() == [
            (1, "test@example.org", "existing-hash", 0)
        ]
        assert db.execute("PRAGMA foreign_key_check").fetchall() == []
    snapshot, = tmp_path.glob("*.pre-v4-*.db")
    with closing(sqlite3.connect(snapshot)) as db:
        assert records(db) == before


@pytest.mark.parametrize("version", [0, 5])
def test_v5_upgrade_preserves_account_and_coach_history(tmp_path, version):
    path = tmp_path / "v5.db"
    with closing(sqlite3.connect(path)) as db:
        db.executescript((BACKEND / "app/migrations/v5.sql").read_text())
        db.executescript(f"""
            INSERT INTO users (id,email,password_hash,created_at,auth_version)
            VALUES (1,'test@example.org','existing-hash','2025-01-01',3);
            INSERT INTO chat_conversations (id,user_id,title,created_at,updated_at)
            VALUES (2,1,'Workout planning','2025-01-01','2025-01-01');
            PRAGMA user_version={version};
        """)
        before = records(db)
    engine = create_engine(f"sqlite:///{path}")
    initialize_database(engine)
    initialize_database(engine)
    snapshot, = tmp_path.glob("*.pre-v6-*.db")
    with closing(sqlite3.connect(snapshot)) as db:
        assert records(db) == before
        assert db.execute("PRAGMA user_version").fetchone() == (version,)
    with closing(sqlite3.connect(path)) as db:
        assert database_state(db) == "current"
        assert db.execute("SELECT id,email,password_hash,auth_version,display_name FROM users").fetchone() == (
            1, "test@example.org", "existing-hash", 3, None
        )
        assert db.execute("SELECT id,user_id,title FROM chat_conversations").fetchone() == (
            2, 1, "Workout planning"
        )
        assert db.execute("PRAGMA foreign_key_check").fetchall() == []


@pytest.mark.parametrize("version", [0, 6])
def test_v6_upgrade_preserves_existing_account_and_workout(tmp_path, version):
    path = tmp_path / "v6.db"
    with closing(sqlite3.connect(path)) as db:
        db.executescript((BACKEND / "app/migrations/v6.sql").read_text())
        db.executescript(f"""
            INSERT INTO users (id,email,password_hash,created_at,display_name)
            VALUES (1,'test@example.org','existing-hash','2025-01-01','Nour');
            INSERT INTO workout_sessions (id,user_id,date,notes)
            VALUES (2,1,'2025-01-02','Workout');
            PRAGMA user_version={version};
        """)
        before = records(db)
    engine = create_engine(f"sqlite:///{path}")
    initialize_database(engine)
    initialize_database(engine)
    snapshot, = tmp_path.glob("*.pre-v7-*.db")
    with closing(sqlite3.connect(snapshot)) as db:
        assert records(db) == before
    with closing(sqlite3.connect(path)) as db:
        assert database_state(db) == "current"
        assert db.execute("SELECT id,display_name,water_goal_ml FROM users").fetchone() == (1, "Nour", 2000)
        assert db.execute("SELECT id,user_id,notes FROM workout_sessions").fetchone() == (2, 1, "Workout")
        assert db.execute("SELECT COUNT(*) FROM water_entries").fetchone() == (0,)


@pytest.mark.parametrize("version", [0, 7])
def test_v7_upgrade_preserves_nutrition_and_bodyweight_profile_and_backs_up(tmp_path, version):
    path = tmp_path / "v7.db"
    with closing(sqlite3.connect(path)) as db:
        db.executescript((BACKEND / "app/migrations/v6.sql").read_text())
        db.executescript((BACKEND / "app/migrations/v7.sql").read_text())
        db.executescript(f"""
            INSERT INTO users (id,email,password_hash,weight_kg,created_at)
            VALUES (1,'test@example.org','existing-hash',73.5,'2025-01-01');
            INSERT INTO foods (id,name,source,calories,protein_g,carbs_g,fat_g)
            VALUES (8,'Rice','custom',101,1,2,3);
            INSERT INTO meal_logs (id,user_id,food_id,date,quantity_g)
            VALUES (7,1,8,'2025-01-02',150);
            INSERT INTO water_entries (id,user_id,date,amount_ml)
            VALUES (9,1,'2025-01-02',250);
            PRAGMA user_version={version};
        """)
        before = records(db)
    engine = create_engine(f"sqlite:///{path}")
    initialize_database(engine)
    initialize_database(engine)
    snapshot, = tmp_path.glob("*.pre-v8-*.db")
    with closing(sqlite3.connect(snapshot)) as db:
        assert records(db) == before
        assert db.execute("PRAGMA user_version").fetchone() == (version,)
    with closing(sqlite3.connect(path)) as db:
        assert database_state(db) == "current"
        assert db.execute("PRAGMA user_version").fetchone() == (VERSION,)
        assert db.execute("PRAGMA foreign_key_check").fetchall() == []
        for table in ("bodyweight_measurements", "bodyweight_imports", "nutrition_day_confirmations"):
            assert db.execute(f"SELECT COUNT(*) FROM {table}").fetchone() == (0,)
        assert db.execute("SELECT id,weight_kg FROM users").fetchone() == (1, 73.5)
        assert db.execute("SELECT id,user_id,food_id,quantity_g FROM meal_logs").fetchone() == (7, 1, 8, 150)
        assert db.execute("SELECT id,user_id,amount_ml FROM water_entries").fetchone() == (9, 1, 250)


def test_failed_v8_upgrade_rolls_back_schema_and_keeps_v7_backup(tmp_path, monkeypatch):
    from app import migrations

    path = tmp_path / "v7-failed.db"
    with closing(sqlite3.connect(path)) as db:
        db.executescript((BACKEND / "app/migrations/v6.sql").read_text())
        db.executescript((BACKEND / "app/migrations/v7.sql").read_text())
        db.execute("PRAGMA user_version=7")

    def fail_after_schema_creation(db):
        db.execute(reference_schema("v8")["bodyweight_measurements"])
        raise RuntimeError("simulated failure")

    monkeypatch.setattr(migrations, "upgrade_v7", fail_after_schema_creation)
    engine = create_engine(f"sqlite:///{path}")
    with pytest.raises(RuntimeError, match="simulated failure"):
        initialize_database(engine)
    snapshot, = tmp_path.glob("*.pre-v8-*.db")
    for sqlite_path in (path, snapshot):
        with closing(sqlite3.connect(sqlite_path)) as db:
            assert catalog(db) == reference_schema("v7")
            assert db.execute("PRAGMA user_version").fetchone() == (7,)

@pytest.mark.parametrize("fail", [False, True])
def test_v9_preserves_populated_v8_and_backup(tmp_path, monkeypatch, fail):
    from app import migrations

    path = tmp_path / "history.db"
    with closing(sqlite3.connect(path)) as db:
        for version in (6, 7, 8):
            db.executescript((BACKEND / f"app/migrations/v{version}.sql").read_text())
        db.executescript("""
            INSERT INTO users(id,email,password_hash,created_at) VALUES (1,'test@example.org','hash','2025-01-01');
            INSERT INTO bodyweight_measurements VALUES (1,1,'2025-01-01',72.5);
            INSERT INTO nutrition_day_confirmations VALUES (1,'2025-01-01','incomplete','sample');
            PRAGMA user_version=8;
        """)
        before = records(db)
    engine = create_engine(f"sqlite:///{path}")
    if fail:
        def interrupted(db):
            db.execute(reference_schema("v9")["nutrition_recommendations"])
            raise RuntimeError("interrupted")
        monkeypatch.setattr(migrations, "upgrade_v8", interrupted)
        with pytest.raises(RuntimeError, match="interrupted"):
            initialize_database(engine)
    else:
        initialize_database(engine)
        initialize_database(engine)
    backup, = tmp_path.glob("*.pre-v9-*.db")
    with closing(sqlite3.connect(backup)) as db:
        assert records(db) == before
    with closing(sqlite3.connect(path)) as db:
        if fail:
            assert records(db) == before and database_state(db) == "v8"
        else:
            assert database_state(db) == "current"
            assert db.execute("SELECT weight_kg FROM bodyweight_measurements").fetchone() == (72.5,)
            assert db.execute("SELECT status FROM nutrition_day_confirmations").fetchone() == ("incomplete",)
            assert db.execute("SELECT COUNT(*) FROM nutrition_recommendations").fetchone() == (0,)
