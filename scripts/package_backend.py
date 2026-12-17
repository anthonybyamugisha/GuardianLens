"""Zip the Django backend for Elastic Beanstalk / CodePipeline.

Usage (from repo root):
    python scripts/package_backend.py

Produces dist/guardianlens-backend.zip containing only what AWS needs:
backend/ (without .env, SQLite DB, caches or tests), requirements.txt,
Procfile and .ebextensions/.
"""

from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
OUTPUT = DIST / "guardianlens-backend.zip"

INCLUDE_FILES = ["requirements.txt", "Procfile"]
INCLUDE_DIRS = [".ebextensions", "backend"]
SKIP_DIRS = {
    "__pycache__",
    ".pytest_cache",
    "staticfiles",
    "media",
    ".mypy_cache",
}
SKIP_SUFFIXES = {".pyc", ".pyo", ".sqlite3", ".sqlite", ".log"}
SKIP_NAMES = {".env", "db.sqlite3"}


def should_skip(path: Path) -> bool:
    if path.name in SKIP_NAMES:
        return True
    if any(part in SKIP_DIRS for part in path.parts):
        return True
    return path.suffix in SKIP_SUFFIXES


def main() -> None:
    DIST.mkdir(exist_ok=True)
    if OUTPUT.exists():
        OUTPUT.unlink()

    with ZipFile(OUTPUT, "w", ZIP_DEFLATED) as archive:
        for name in INCLUDE_FILES:
            path = ROOT / name
            if path.exists():
                archive.write(path, path.relative_to(ROOT).as_posix())

        for dirname in INCLUDE_DIRS:
            base = ROOT / dirname
            if not base.exists():
                continue
            for path in sorted(base.rglob("*")):
                if not path.is_file():
                    continue
                relative = path.relative_to(ROOT)
                if should_skip(relative):
                    continue
                archive.write(path, relative.as_posix())

    print(f"Created {OUTPUT} ({OUTPUT.stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
