"""Back up or restore an SQLite database to a new path."""
import argparse
import sqlite3
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.sqlite_backup import copy_database


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["backup", "restore"])
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path, help="New file in an existing directory")
    args = parser.parse_args()
    try:
        copy_database(args.source, args.destination)
    except (OSError, ValueError, sqlite3.Error) as error:
        parser.exit(1, f"{args.action} failed: {error}\n")
    print(f"{args.action} complete: {args.destination.resolve()}")


if __name__ == "__main__":
    main()
