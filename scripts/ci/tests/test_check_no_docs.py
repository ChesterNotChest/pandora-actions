import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("check_no_docs", Path(__file__).resolve().parents[1] / "check_no_docs.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class NoDocsTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        subprocess.run(["git", "init", "-q", str(self.root)], check=True)

    def test_clean_and_archived_evidence_pass(self):
        p = self.root / "openspec/changes/archive/2026-01-01-change/evidence/a.md"
        p.parent.mkdir(parents=True)
        p.write_text("evidence")
        self.assertEqual(module.find_docs(self.root), [])

    def test_empty_root_docs_fails(self):
        (self.root / "docs").mkdir()
        self.assertIn("docs/", module.find_docs(self.root))

    def test_nested_untracked_and_tracked_docs_fail(self):
        p = self.root / "module/docs/file.md"
        p.parent.mkdir(parents=True)
        p.write_text("content")
        self.assertIn("module/docs/file.md", module.find_docs(self.root))
        subprocess.run(["git", "-C", str(self.root), "add", "module/docs/file.md"], check=True)
        self.assertIn("module/docs/file.md", module.find_docs(self.root))

    def test_ignored_dependencies_do_not_fail(self):
        (self.root / ".gitignore").write_text(".cache/\n")
        p = self.root / ".cache/vendor/docs/a.md"
        p.parent.mkdir(parents=True)
        p.write_text("ignored")
        self.assertEqual(module.find_docs(self.root), [])


if __name__ == "__main__":
    unittest.main()
