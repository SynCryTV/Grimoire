"""Refresh the complete Forever data set, or check a tagged build without changing it."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TABLES = {
    "Gear": "Updated gear and trinket recommendations for the Forever progression stages.",
    "Guide": "Updated role guides, including stat priorities and preparation recommendations.",
    "Sets": "Updated dungeon and raid set information, including sources and turn-ins.",
}
TOC = Path("GrimoireForever.toc")
NOTES = Path("Forever/CHANGELOG.md")
DATA = Path("Forever/Data")


def run(tool, *args):
    subprocess.run([sys.executable, "-B", "-X", "utf8", ROOT / "tools" / f"{tool}.py", *args],
                   cwd=ROOT, check=True)


def plan(root, folder, check):
    changes = {}
    notes = []
    for name, note in TABLES.items():
        path = DATA / f"{name}.lua"
        fresh = (folder / path.name).read_text(encoding="utf-8")
        if fresh != (root / path).read_text(encoding="utf-8"):
            changes[path] = fresh
            notes.append("- " + note)
    if not changes:
        return None, {}
    if check:
        raise ValueError("Data differs from live sources: " + ", ".join(map(str, changes)))
    toc = (root / TOC).read_text(encoding="utf-8")
    old, = re.findall(r"^## Version: (.+)$", toc, re.M)
    if not re.fullmatch(r"\d+\.\d+\.\d+", old):
        raise ValueError("Daily updates require an existing stable Forever version")
    base, patch = old.rsplit(".", 1)
    version = f"{base}.{int(patch) + 1}"
    history = (root / NOTES).read_text(encoding="utf-8")
    header, sep, body = history.partition("\n## ")
    if not sep or body.splitlines()[0] != old or f"\n## {version}\n" in history:
        raise ValueError("Unexpected Forever changelog history")
    changes[TOC] = toc.replace(f"## Version: {old}\n", f"## Version: {version}\n")
    changes[NOTES] = header + sep + version + "\n\n" + "\n".join(notes) + "\n" + sep + body
    return version, changes


def refresh(root, check):
    with tempfile.TemporaryDirectory(prefix="grimoire-forever-") as directory:
        folder = Path(directory)
        for name in TABLES:
            run(name.lower(), "--output", folder / f"{name}.lua")
        run("validate", folder)
        version, changes = plan(root, folder, check)
    originals = {path: (root / path).read_bytes() for path in changes}
    try:
        for path, data in changes.items():
            (root / path).write_text(data, encoding="utf-8", newline="\n")
    except OSError:
        for path, data in originals.items():
            if (root / path).read_bytes() != data:
                (root / path).write_bytes(data)
        raise
    return version, changes


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail if any packaged table differs from live sources.")
    version, changes = refresh(ROOT, parser.parse_args().check)
    message = (f"Prepared Grimoire Forever v{version} with " + ", ".join(p.name for p in changes if p.parent == DATA)
               if version else "All Forever sources checked. No data changes.")
    print(message)
    if os.getenv("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as log:
            print(message, file=log)
    if version and os.getenv("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as log:
            print(f"version={version}", file=log)
