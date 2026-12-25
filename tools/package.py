"""Package the Forever client only. Upload requires a matching Forever tag."""
import argparse
from datetime import datetime, timezone
import hashlib
import os
from pathlib import Path
import re
import runpy
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
TOC = "GrimoireForever.toc"
GAME = "1.60.1"
FOREVER = 88568
ART = ["icon.tga"] + ["Core/UI/" + name for name in (
    "AlegreyaSC-Bold.ttf", "Lato-Bold.ttf", "alegreyasc-OFL.txt", "lato-OFL.txt",
    "Headers.tga", "Sigils.tga", "Binding.tga",
)]
NOTES = "Forever/CHANGELOG.md"


def manifest():
    lines = (ROOT / TOC).read_text(encoding="utf-8-sig").splitlines()
    for field in ("Interface: 16001", "Title: Grimoire Forever", "X-Curse-Project-ID: 1702360",
                  "SavedVariables: GrimoireForeverDB", "SavedVariablesPerCharacter: GrimoireForeverCharDB"):
        if "## " + field not in lines:
            raise ValueError(f"Bad metadata: {field}")
    version, = [line.split(": ", 1)[1] for line in lines if line.startswith("## Version: ")]
    if not re.fullmatch(r"\d+\.\d+\.\d+(?:-beta\.[1-9]\d*)?", version):
        raise ValueError("Expected a stable or beta Forever version")
    modules = [line.replace("\\", "/") for line in lines if line.strip() and not line.startswith("#")]
    if len(set(modules)) != len(modules) or any(
        not re.fullmatch(r"(?:Core/(?:UI/)?\w+|Content/Settings|Forever/(?:Data/)?\w+)\.lua", m)
        for m in modules
    ):
        raise ValueError("Unexpected module in Forever manifest")
    for path in ("Gear", "Guide", "Sets"):
        if f"Forever/Data/{path}.lua" not in modules:
            raise ValueError("Missing Forever data")
    return version, [TOC] + modules + ART + [NOTES]


def build(directory):
    version, files = manifest()
    payload = {}
    for filename in files:
        p = ROOT / filename
        if not p.resolve().is_relative_to(ROOT) or not p.stat().st_size:
            raise ValueError(f"Missing file: {filename}")
        data = p.read_bytes()
        if p.suffix in {".lua", ".toc", ".md", ".txt"}:
            data = data.replace(b"\r\n", b"\n")
        payload["GrimoireForever/" + filename] = data
    directory.mkdir(parents=True, exist_ok=True)
    target = directory / f"GrimoireForever-v{version}.zip"
    with zipfile.ZipFile(target, "w") as archive:
        for name, data in payload.items():
            entry = zipfile.ZipInfo(name, (2026, 12, 25, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    with zipfile.ZipFile(target) as archive:
        if archive.namelist() != list(payload) or any(archive.read(k) != v for k, v in payload.items()):
            raise ValueError("Package integrity failure")
    print(f"Verified {target.name} ({len(files)} files) SHA256 {hashlib.sha256(target.read_bytes()).hexdigest()}", flush=True)
    return version, target


def metadata(versions, version):
    ids = [row["id"] for row in versions if row.get("gameVersionTypeID") == FOREVER and row.get("name") == GAME]
    if len(ids) != 1:
        raise ValueError(f"Cannot uniquely resolve CurseForge WoW Forever {GAME}")
    notes = (ROOT / NOTES).read_text(encoding="utf-8").split("\n## ")
    current, = [s for s in notes[1:] if s.splitlines()[0] == version]
    changes = current.partition("\n")[2].strip()
    if not changes:
        raise ValueError("Missing release notes")
    return {"displayName": f"Grimoire Forever v{version}", "releaseType": "beta" if "-beta." in version else "release",
            "gameVersions": ids, "isMarkedForManualRelease": False,
            "changelog": changes, "changelogType": "markdown"}


def mirror_github(api, tag, target, meta):
    """Reuse the exact release ZIP on retries. Leave the Retail latest pointer alone."""
    repo = api["REPO"]
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        notes = folder / "notes.md"
        notes.write_text(meta["changelog"] + "\n", encoding="utf-8")
        if subprocess.run(["gh", "release", "view", tag, "--repo", repo],
                          stdout=subprocess.DEVNULL).returncode:
            subprocess.run(["gh", "release", "create", tag, str(target), "--repo", repo,
                            "--title", meta["displayName"], "--verify-tag", "--latest=false",
                            "--notes-file", str(notes)], check=True)
        release = api["github"](f"releases/tags/{tag}")
        if (release["draft"] or release["prerelease"] or release["tag_name"] != tag
                or (release["body"] or "").replace("\r\n", "\n").strip() != meta["changelog"]):
            raise ValueError("Mismatched GitHub release or notes")
        asset, = [a for a in release["assets"] if a["name"] == target.name and a["state"] == "uploaded"]
        subprocess.run(["gh", "release", "download", tag, "--repo", repo, "--pattern", target.name,
                        "--dir", str(folder)], check=True)
        downloaded = folder / target.name
        data = downloaded.read_bytes()
        if asset["digest"] != "sha256:" + hashlib.sha256(data).hexdigest():
            raise ValueError("GitHub release digest mismatch")
        if data != target.read_bytes():
            raise ValueError("GitHub ZIP differs from the verified Forever archive")


def verify_import(github, tag, sha, target):
    """Match the exact artifact from the scraper's live-source and unpacked UI checks."""
    ref = github(f"git/ref/tags/{tag}")["object"]
    if ref["type"] != "tag":
        raise ValueError("Missing annotated Forever import tag")
    record = github("git/tags/" + ref["sha"])
    digest = hashlib.sha256(target.read_bytes()).hexdigest()
    if (record["tag"] != tag or record["object"]["type"] != "commit" or record["object"]["sha"] != sha
            or record["message"].strip() != "Grimoire Forever verified SHA256 " + digest):
        raise ValueError("Package does not match the live-checked Forever import")
    when = datetime.fromisoformat(record["tagger"]["date"].replace("Z", "+00:00"))
    if not -60 <= (datetime.now(timezone.utc) - when).total_seconds() < 86400:
        raise ValueError("Run a fresh Forever source check before publishing")
    print(f"Verified the daily import SHA256 {digest}", flush=True)


def publish(version, target):
    tag = "forever-v" + version
    if (os.getenv("GITHUB_REF") != "refs/tags/" + tag or os.getenv("GITHUB_EVENT_NAME") != "push"
            or os.getenv("GITHUB_REPOSITORY") != "SynCryTV/Grimoire"):
        raise ValueError("Only a matching Forever tag can publish this package")
    api = runpy.run_path(str(ROOT / ".github/publish.py"))
    if api["PROJECT"] != 1702360:
        raise ValueError("Wrong CurseForge project")
    github = api["github"]
    sha = os.environ["GITHUB_SHA"]
    if github(f"commits/{tag}")["sha"] != sha:
        raise ValueError("Tag does not match the checkout")
    context = "curseforge/" + tag
    for status in github(f"commits/{sha}/statuses?per_page=100"):
        if status["context"] == context and status["state"] == "success":
            print(f"Already uploaded. {status['target_url']}")
            return
    meta = metadata(api["curseforge"]("game/wow/versions"), version)
    if github("commits/forever")["sha"] != sha:
        raise ValueError("This tag is no longer the Forever branch tip")
    if meta["releaseType"] == "release":
        verify_import(github, tag, sha, target)
        mirror_github(api, tag, target, meta)
    print(f"WoW Forever {GAME} only, type {FOREVER}, versions {meta['gameVersions']}, {meta['releaseType']}", flush=True)
    file_id = api["upload"](target, meta)
    url = f"https://www.curseforge.com/wow/addons/grimoire/files/{file_id}"
    print(f"CurseForge accepted {target.name}. {url}", flush=True)
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as log:
        print(f"[Grimoire Forever v{version}]({url}) submitted for WoW Forever {GAME}.", file=log)
    github(f"statuses/{sha}", "-f", "state=success", "-f", f"context={context}",
           "-f", f"target_url={url}", "-f", f"description=CurseForge Forever file {file_id}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT / "build")
    parser.add_argument("--upload", action="store_true")
    args = parser.parse_args()
    version, target = build(args.out)
    if args.upload:
        publish(version, target)
