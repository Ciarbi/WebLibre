#!/usr/bin/env python3
"""Tests for scripts/release/check_build_number.py (D4 build-number rule)."""

import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("check_build_number.py")
PUBSPEC = "apps/weblibre/pubspec.yaml"


class BuildNumberTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.repo = Path(self.tmp.name) / "repo"
        self.repo.mkdir()
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "WebLibre test")
        self.git("config", "user.email", "test@example.com")
        self.write_pubspec("0.1.0+1")
        self.commit("initial")
        # Give the first tag a parent so `tag^` resolves; a tag on a root
        # commit is a separate edge case.
        self.git("commit", "-q", "--allow-empty", "-m", "prepare")

    def git(self, *args, check=True):
        return subprocess.run(
            ["git", *args],
            cwd=self.repo,
            check=check,
            capture_output=True,
            text=True,
        )

    def write_pubspec(self, version):
        path = self.repo / PUBSPEC
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(f"name: weblibre\nversion: {version}\n")

    def commit(self, message):
        self.git("add", "-A")
        self.git("commit", "-q", "-m", message)

    def tag(self, name, annotated=True):
        if annotated:
            self.git("tag", "-a", name, "-m", name)
        else:
            self.git("tag", name)

    def run_script(self, tag):
        return subprocess.run(
            ["python3", str(SCRIPT), tag],
            cwd=self.repo,
            capture_output=True,
            text=True,
        )

    def test_first_tag_passes(self):
        self.tag("v0.1.0")
        result = self.run_script("v0.1.0")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("+1", result.stdout)

    def test_root_commit_tag_passes(self):
        root = self.git("rev-list", "--max-parents=0", "main").stdout.strip()
        self.git("tag", "-a", "v0.1.0", root, "-m", "v0.1.0")
        result = self.run_script("v0.1.0")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("+1", result.stdout)

    def test_later_tag_with_higher_build_number_passes(self):
        self.tag("v0.1.0")
        self.write_pubspec("0.1.1+2")
        self.commit("bump build number")
        self.tag("v0.1.1")
        result = self.run_script("v0.1.1")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("+2 > +1", result.stdout)

    def test_later_tag_with_equal_build_number_fails(self):
        self.tag("v0.1.0")
        self.write_pubspec("0.1.1+1")
        self.commit("reuse build number")
        self.tag("v0.1.1")
        result = self.run_script("v0.1.1")
        self.assertEqual(result.returncode, 1)
        self.assertIn("not greater", result.stderr)

    def test_later_tag_with_lower_build_number_fails(self):
        self.tag("v0.1.0")
        self.write_pubspec("0.1.1+0")
        self.commit("lower build number")
        self.tag("v0.1.1")
        result = self.run_script("v0.1.1")
        self.assertEqual(result.returncode, 1)
        self.assertIn("not greater", result.stderr)

    def test_lightweight_tag_fails(self):
        self.tag("v0.1.0", annotated=False)
        result = self.run_script("v0.1.0")
        self.assertEqual(result.returncode, 1)
        self.assertIn("lightweight tag", result.stderr)

    def test_tag_without_build_number_fails(self):
        self.write_pubspec("0.1.0")
        self.commit("missing build number")
        self.tag("v0.1.0")
        result = self.run_script("v0.1.0")
        self.assertEqual(result.returncode, 1)
        self.assertIn("no build number", result.stderr)


if __name__ == "__main__":
    unittest.main()
