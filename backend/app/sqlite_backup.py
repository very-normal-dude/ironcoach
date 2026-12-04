"""Create consistent SQLite copies without replacing an existing file."""
import os
import sqlite3
import tempfile
from contextlib import closing
from pathlib import Path


def copy_database(source: Path, destination: Path) -> None:
    source = source.resolve(strict=True)
    if destination.exists():
        raise FileExistsError(f"Choose a new destination: {destination}")
    with tempfile.TemporaryDirectory(dir=destination.parent) as folder:
        staged = Path(folder) / "snapshot.db"
        with closing(sqlite3.connect(source.as_uri() + "?mode=ro", uri=True)) as reader:
            if not reader.execute("SELECT 1 FROM sqlite_master WHERE type='table'").fetchone():
                raise ValueError("Source has no database tables.")
            with closing(sqlite3.connect(staged)) as writer:
                reader.backup(writer)
                if writer.execute("PRAGMA integrity_check").fetchall() != [("ok",)]:
                    raise ValueError("SQLite integrity check failed.")
        # Publish only a finished snapshot. A competing creator cannot be overwritten.
        staged.chmod(0o600)
        if os.name == "nt":
            # Windows rename is atomic within this directory and fails if the destination exists.
            os.rename(staged, destination)
        else:
            os.link(staged, destination)
