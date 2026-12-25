"""Offline release checks. No network, repository writes or publishing credentials."""
from datetime import datetime, timedelta, timezone
import hashlib
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import package
import refresh
import validate


class RefreshTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.folder = self.root / refresh.DATA
        self.folder.mkdir(parents=True)
        for name in refresh.TABLES:
            (self.folder / f"{name}.lua").write_bytes(b"old\r\n")
        (self.root / refresh.TOC).write_text("## Version: 1.0.9\n")
        (self.root / refresh.NOTES).write_text("# Test\n\n## 1.0.9\n\nPrevious\n")

    def snapshot(self):
        return {p: p.read_bytes() for p in self.root.rglob("*") if p.is_file()}

    def simulate(self, changed=(), fail="", check=False):
        calls = []

        def generate(name, *args):
            calls.append(name)
            if name == fail:
                raise RuntimeError("source or validation failed")
            if name != "validate":
                self.assertEqual(args[0], "--output")
                self.assertFalse(args[1].exists())
                args[1].write_bytes(b"new\n" if name in changed else b"old\n")
            else:
                self.assertEqual({p.stem for p in args[0].glob("*.lua")}, set(refresh.TABLES))

        with patch.object(refresh, "run", generate):
            result = refresh.refresh(self.root, check)
        self.assertEqual(calls, ["gear", "guide", "sets", "validate"])
        return result

    def test_no_change_ignores_line_endings(self):
        before = self.snapshot()
        self.assertEqual(self.simulate(), (None, {}))
        self.assertEqual(self.snapshot(), before)

    def test_update_changes_only_requested_tables_and_bumps_once(self):
        version, files = self.simulate(("gear", "sets"))
        self.assertEqual(version, "1.0.10")
        self.assertEqual(set(files), {refresh.DATA / "Gear.lua", refresh.DATA / "Sets.lua",
                                     refresh.NOTES, refresh.TOC})
        self.assertIn("## Version: 1.0.10\n", files[refresh.TOC])
        self.assertIn("## 1.0.10\n\n- Updated gear", files[refresh.NOTES])
        self.assertTrue(files[refresh.NOTES].endswith("## 1.0.9\n\nPrevious\n"))
        self.assertEqual(self.simulate(("gear", "sets")), (None, {}))

    def test_failed_checks_leave_no_partial_data(self):
        before = self.snapshot()
        for stage in ("gear", "guide", "sets", "validate"):
            with self.assertRaises(RuntimeError):
                self.simulate(("gear",), fail=stage)
            self.assertEqual(self.snapshot(), before)
        with self.assertRaisesRegex(ValueError, "differs"):
            self.simulate(("guide",), check=True)
        self.assertEqual(self.snapshot(), before)

    def test_beta_cannot_be_auto_promoted(self):
        (self.root / refresh.TOC).write_text("## Version: 1.0.0-beta.1\n")
        with self.assertRaisesRegex(ValueError, "stable"):
            self.simulate(("gear",))

    def test_write_failure_rolls_back(self):
        before = self.snapshot()
        original = Path.write_text

        def write(path, *args, **kwargs):
            if path == self.root / refresh.NOTES:
                raise OSError("simulated failure")
            return original(path, *args, **kwargs)

        with patch.object(Path, "write_text", write), self.assertRaises(OSError):
            self.simulate(("gear", "sets"))
        self.assertEqual(self.snapshot(), before)


class ReleaseTests(unittest.TestCase):
    def test_edition_and_release_notes(self):
        version, paths = package.manifest()
        versions = [{"name": package.GAME, "gameVersionTypeID": edition, "id": i}
                    for i, edition in enumerate((517, package.FOREVER), 1)]
        with self.assertRaises(ValueError):
            package.metadata(versions[:1], version)
        meta = package.metadata(versions, version)
        self.assertEqual(meta["gameVersions"], [2])
        self.assertEqual(meta["releaseType"], "beta" if "-beta." in version else "release")
        self.assertNotIn("\n## ", meta["changelog"])
        self.assertNotIn("Grimoire.toc", paths)
        self.assertFalse(any(f.startswith("tools/") for f in paths))

    def test_retail_or_wrong_forever_tag_never_uploads(self):
        for ref in ("refs/heads/forever", "refs/tags/v1.0.0", "refs/tags/forever-v1.0.1"):
            with patch.dict(os.environ, GITHUB_REF=ref, GITHUB_REPOSITORY="SynCryTV/Grimoire",
                            GITHUB_EVENT_NAME="push"), self.assertRaises(ValueError):
                package.publish("1.0.0", None)

    def test_verified_package_is_bound_to_commit_and_fresh_import(self):
        target = Path(__file__)
        now = datetime.now(timezone.utc)
        record = {"tag": "forever-v1.0.0", "object": {"type": "commit", "sha": "abc"},
                  "tagger": {"date": now.isoformat()},
                  "message": "Grimoire Forever verified SHA256 " + hashlib.sha256(target.read_bytes()).hexdigest()}

        def github(endpoint):
            if endpoint.startswith("git/ref/"):
                return {"object": {"type": "tag", "sha": "def"}}
            return record

        package.verify_import(github, record["tag"], "abc", target)
        for sha, path in (("bad", target), ("abc", Path(package.__file__))):
            with self.assertRaises(ValueError):
                package.verify_import(github, record["tag"], sha, path)
        record["tagger"]["date"] = (now - timedelta(days=2)).isoformat()
        with self.assertRaises(ValueError):
            package.verify_import(github, record["tag"], "abc", target)

    def test_incomplete_tables_are_rejected(self):
        for check in (validate.check_gear, validate.check_guides, validate.check_sets):
            with self.assertRaises((ValueError, KeyError)):
                check({})


if __name__ == "__main__":
    unittest.main()
