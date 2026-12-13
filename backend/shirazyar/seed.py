import argparse
import json
import re
import unicodedata
from pathlib import Path

from pydantic import TypeAdapter
from sqlalchemy import select
from sqlalchemy.orm import Session

from .config import get_settings
from .db import build_engine
from .models import Destination
from .schemas import SeedDestination


def slugify(value: str) -> str:
    normalized = (
        unicodedata.normalize("NFKD", value).encode("ascii", "ignore").decode().lower()
    )
    slug = re.sub(r"[^a-z0-9]+", "-", normalized).strip("-")
    if not slug:
        raise ValueError(f"cannot derive an ASCII slug for {value!r}")
    return slug


def import_seed(path: Path, db: Session) -> int:
    raw = json.loads(path.read_text(encoding="utf-8"))
    rows = TypeAdapter(list[SeedDestination]).validate_python(raw)
    for item in rows:
        slug = slugify(item.name)
        destination = db.scalar(select(Destination).where(Destination.slug == slug))
        values = {
            "name": item.name,
            "latitude": item.latitude,
            "longitude": item.longitude,
            "categories": item.categories,
            "source_urls": [str(url) for url in item.source_urls],
            "verification_status": "unverified",
            "is_published": False,
        }
        if destination:
            for key, value in values.items():
                setattr(destination, key, value)
        else:
            db.add(Destination(slug=slug, **values))
    db.commit()
    return len(rows)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Import unverified destination seed data"
    )
    parser.add_argument(
        "path", type=Path, nargs="?", default=Path("seed/destinations.json")
    )
    args = parser.parse_args()
    engine = build_engine(get_settings())
    with Session(engine) as db:
        count = import_seed(args.path, db)
    print(f"Imported {count} unverified destinations")


if __name__ == "__main__":
    main()
