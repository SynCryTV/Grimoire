"""Build version-specific notes and mirror the latest stable Grimoire ZIP."""
import hashlib
import http.client
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import zipfile

PROJECT = 1702360
RETAIL = 517
REPO = "SynCryTV/Grimoire"


def notes(version, text):
    # The scraper prepends one level-two heading per patch.
    sections = re.split(r"(?m)^##[ \t]+([^\r\n]+)\r?$", text)
    matches = [body.strip() for title, body in zip(sections[1::2], sections[2::2])
               if title.strip() in (version, f"v{version}")]
    if len(matches) != 1 or not matches[0]:
        raise ValueError(f"Expected one non-empty CHANGELOG.md section for {version}")
    return matches[0]


def toc_version(toc):
    match = re.search(r"(?m)^## Version:[ \t]*(\d+\.\d+\.\d+)[ \t]*\r?$", toc)
    if not match:
        raise ValueError("Invalid Grimoire.toc version")
    return match[1]


def inspect_zip(path, tag, digest):
    if digest != "sha256:" + hashlib.sha256(path.read_bytes()).hexdigest():
        raise ValueError("ZIP digest does not match the GitHub release")
    with zipfile.ZipFile(path) as archive:
        toc = archive.read("Grimoire/Grimoire.toc").decode("utf-8-sig")
        if "v" + toc_version(toc) != tag or archive.testzip() is not None:
            raise ValueError("Corrupt archive or mismatched tag")
        names = set(archive.namelist())
        if any(not name.startswith("Grimoire/") or ".." in name.split("/") for name in names):
            raise ValueError("Unexpected archive layout")
        for line in toc.splitlines():
            if line.strip().endswith(".lua") and "Grimoire/" + line.strip().replace("\\", "/") not in names:
                raise ValueError(f"Missing TOC file {line}")
    match = re.search(r"(?m)^## Interface:[ \t]*(\d{5,6})[ \t]*\r?$", toc)
    if not match:
        raise ValueError("Expected one WoW Retail interface in Grimoire.toc")
    number = int(match[1])
    return f"{number // 10000}.{number // 100 % 100}.{number % 100}"


def github(endpoint, *args):
    raw = subprocess.check_output(["gh", "api", f"repos/{REPO}/{endpoint}", *args])
    return json.loads(raw)


def curseforge(endpoint, body=None, content_type=None):
    token = os.environ.get("CURSEFORGE_API_TOKEN", "").strip()
    if not token:
        raise ValueError("CURSEFORGE_API_TOKEN is missing")
    headers = {"X-Api-Token": token, "User-Agent": "Grimoire-Release", "Accept": "application/json"}
    if content_type:
        headers["Content-Type"] = content_type
    conn = http.client.HTTPSConnection("wow.curseforge.com", timeout=90)
    try:
        conn.request("GET" if body is None else "POST", "/api/" + endpoint, body, headers)
        res = conn.getresponse()
        data = res.read()
        if not 200 <= res.status < 300:
            raise RuntimeError(f"CurseForge {endpoint} returned HTTP {res.status}")
        return json.loads(data)
    finally:
        conn.close()


def metadata(tag, changelog, version, versions):
    ids = [row["id"] for row in versions
           if row.get("gameVersionTypeID") == RETAIL and row.get("name") == version]
    if len(ids) != 1:
        raise ValueError(f"Could not uniquely resolve WoW Retail {version} on CurseForge")
    if not changelog.strip():
        raise ValueError("Missing GitHub release notes")
    return {"displayName": f"Grimoire {tag}", "releaseType": "release",
            "gameVersions": ids, "isMarkedForManualRelease": False,
            "changelog": changelog.strip(), "changelogType": "markdown"}


def upload(path, meta):
    boundary = os.urandom(24).hex()
    body = (f'--{boundary}\r\nContent-Disposition: form-data; name="metadata"\r\n\r\n'
            f'{json.dumps(meta)}\r\n--{boundary}\r\n'
            f'Content-Disposition: form-data; name="file"; filename="{path.name}"\r\n'
            'Content-Type: application/zip\r\n\r\n').encode()
    body += path.read_bytes() + f"\r\n--{boundary}--\r\n".encode()
    result = curseforge(f"projects/{PROJECT}/upload-file", body, f"multipart/form-data; boundary={boundary}")
    file_id = int(result["id"])
    if file_id <= 0:
        raise ValueError("Missing CurseForge file ID")
    return file_id


def sync():
    release = github("releases/latest")
    tag = release["tag_name"]
    if release["draft"] or release["prerelease"] or not re.fullmatch(r"v\d+\.\d+\.\d+", tag):
        raise ValueError("Expected a stable Grimoire release")
    if os.getenv("EXPECTED_TAG") and os.environ["EXPECTED_TAG"] != tag:
        print(f"Skipping older release. Latest is {tag}.")
        return
    sha = github(f"commits/{tag}")["sha"]
    context = f"curseforge/{tag}"
    statuses = github(f"commits/{sha}/statuses?per_page=100")
    previous = next((s for s in statuses if s["context"] == context), None)
    if previous and previous["state"] == "success":
        print(f"Already uploaded {tag}. {previous['target_url']}")
        return

    filename = f"Grimoire-{tag}.zip"
    asset, = [a for a in release["assets"] if a["name"] == filename and a["state"] == "uploaded"]
    folder = Path(os.environ["RUNNER_TEMP"])
    subprocess.run(["gh", "release", "download", tag, "--repo", REPO, "--pattern", filename,
                    "--dir", str(folder)], check=True)
    path = folder / filename
    version = inspect_zip(path, tag, asset["digest"])
    meta = metadata(tag, release["body"] or "", version, curseforge("game/wow/versions"))
    print(f"Verified {filename}, Retail {version}, project {PROJECT}", flush=True)
    if github("releases/latest")["id"] != release["id"]:
        raise RuntimeError("The latest release changed while preparing the upload")
    file_id = upload(path, meta)
    url = f"https://www.curseforge.com/wow/addons/grimoire/files/{file_id}"
    print(f"CurseForge accepted {filename}. {url}", flush=True)
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as log:
        print(f"[Grimoire {tag}]({url}) submitted for WoW Retail {version}.", file=log)
    github(f"statuses/{sha}", "-f", "state=success", "-f", f"context={context}",
           "-f", f"target_url={url}", "-f", f"description=CurseForge file {file_id}")


if __name__ == "__main__":
    if sys.argv[1:] == ["notes"]:
        version = toc_version(Path("Grimoire.toc").read_text(encoding="utf-8-sig"))
        body = notes(version, Path("CHANGELOG.md").read_text(encoding="utf-8-sig"))
        (Path(os.environ["RUNNER_TEMP"]) / "notes.md").write_text(body + "\n", encoding="utf-8")
        print("v" + version)
    elif sys.argv[1:] == ["upload"]:
        sync()
    else:
        sys.exit("Use notes or upload")
