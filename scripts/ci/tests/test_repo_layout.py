"""Repository-shape checks that do not need a build."""
import subprocess
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[3]


class RepoLayoutTest(unittest.TestCase):
    def test_required_project_directories_exist(self):
        for name in ("openspec", "pandora_actions", "pandora_server"):
            self.assertTrue((ROOT / name).is_dir(), name)

    def test_legacy_server_directories_are_absent(self):
        self.assertFalse((ROOT / "pandora_server/backend").exists())
        self.assertFalse((ROOT / "pandora_server/frontend").exists())

    def test_gitignore_covers_build_ide_and_os_paths(self):
        samples = [
            "pandora_actions/build/example",
            "pandora_actions/.dart_tool/example",
            "pandora_server/target/example",
            "pandora_actions/node_modules/example",
            ".idea/workspace.xml",
            ".vscode/settings.json",
            ".DS_Store",
            "Thumbs.db",
        ]
        for sample in samples:
            with self.subTest(sample=sample):
                result = subprocess.run(
                    ["git", "-C", str(ROOT), "check-ignore", "-q", sample],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.PIPE,
                )
                self.assertEqual(result.returncode, 0, result.stderr.decode("utf-8", "replace"))

    def test_client_readme_documents_admin_ui_entrypoint_and_build_command(self):
        readme = (ROOT / "pandora_actions/README.md").read_text(encoding="utf-8")
        self.assertIn("管理后台 UI 也在本工程内", readme)
        self.assertIn("lib/main_admin.dart", readme)
        self.assertIn("flutter build web", readme)


if __name__ == "__main__":
    unittest.main()
